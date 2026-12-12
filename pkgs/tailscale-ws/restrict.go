// SPDX-License-Identifier: 0BSD

// Command restrict runs the browser fixture with additional socket denials.
// The test image has loopback only. Keep the Docker restrictions in place.
package main

import (
	"errors"
	"log"
	"os"
	"runtime"
	"unsafe"

	"golang.org/x/sys/unix"
)

func main() {
	if len(os.Args) != 2 || (runtime.GOARCH != "amd64" && runtime.GOARCH != "arm64") {
		log.Fatal("supply unix, route or both on a native amd64 or arm64 host")
	}
	var families []uint32
	switch os.Args[1] {
	case "unix":
		families = []uint32{unix.AF_UNIX}
	case "route":
		families = []uint32{unix.AF_NETLINK}
	case "both":
		families = []uint32{unix.AF_UNIX, unix.AF_NETLINK}
	default:
		log.Fatal("unknown socket restriction")
	}
	// seccomp_data.nr is at byte 0. args[0] starts at byte 16. Both
	// native targets use little endian. Refuse all netlink protocols for
	// the route test. The child cannot substitute another socket family.
	code := []unix.SockFilter{
		{Code: unix.BPF_LD | unix.BPF_W | unix.BPF_ABS, K: 0},
		{Code: unix.BPF_JMP | unix.BPF_JEQ | unix.BPF_K, K: unix.SYS_SOCKET, Jt: 1},
		{Code: unix.BPF_RET | unix.BPF_K, K: unix.SECCOMP_RET_ALLOW},
		{Code: unix.BPF_LD | unix.BPF_W | unix.BPF_ABS, K: 16},
	}
	for _, family := range families {
		code = append(code, unix.SockFilter{Code: unix.BPF_JMP | unix.BPF_JEQ | unix.BPF_K, K: family, Jf: 1},
			unix.SockFilter{Code: unix.BPF_RET | unix.BPF_K, K: unix.SECCOMP_RET_ERRNO | uint32(unix.EPERM)})
	}
	code = append(code, unix.SockFilter{Code: unix.BPF_RET | unix.BPF_K, K: unix.SECCOMP_RET_ALLOW})
	program := unix.SockFprog{Len: uint16(len(code)), Filter: &code[0]}
	runtime.LockOSThread()
	if err := unix.Prctl(unix.PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0); err != nil {
		log.Fatal(err)
	}
	if _, _, err := unix.Syscall(unix.SYS_SECCOMP, unix.SECCOMP_SET_MODE_FILTER, 0, uintptr(unsafe.Pointer(&program))); err != 0 {
		log.Fatal(err)
	}
	runtime.KeepAlive(code)
	for _, family := range families {
		if _, err := unix.Socket(int(family), unix.SOCK_DGRAM, 0); !errors.Is(err, unix.EPERM) {
			log.Fatal("socket denial missing")
		}
	}
	test := "/fixtures/tailscaled.test"
	log.Fatal(unix.Exec(test, []string{test, "-test.run=^TestRelayPatchP(24Browser|28Transfer|30Trial|31DeviceApproval)$", "-test.v", "-test.timeout=120s"}, os.Environ()))
}
