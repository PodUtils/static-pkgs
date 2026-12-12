// SPDX-License-Identifier: 0BSD

// Command check-profile tests the shipped daemon in a network namespace
// with loopback only. No part of the test uses an external service.
package main

import (
	"bytes"
	"context"
	"io"
	"log"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"strings"
	"sync/atomic"
	"time"
)

func listeners() int {
	count := 0
	for _, path := range []string{"/proc/net/tcp", "/proc/net/tcp6"} {
		data, err := os.ReadFile(path)
		if os.IsNotExist(err) && path == "/proc/net/tcp6" {
			continue
		}
		if err != nil {
			log.Fatal(err)
		}
		for _, line := range strings.Split(string(data), "\n") {
			if fields := strings.Fields(line); len(fields) > 3 && fields[3] == "0A" {
				count++
			}
		}
	}
	return count
}

func main() {
	var attempts atomic.Int32
	var unexpected atomic.Bool
	proxy := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		attempts.Add(1)
		if listeners() != 1 || r.Method != "CONNECT" || r.Host != "controlplane.tailscale.com:443" {
			unexpected.Store(true)
		}
		w.WriteHeader(http.StatusForbidden)
	}))
	defer proxy.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	private, output, err := os.Pipe()
	if err != nil {
		log.Fatal(err)
	}
	defer private.Close()
	cmd := exec.CommandContext(ctx, "/fixtures/bin/tailscaled", "userspace", "--profile=standard", "--approval-fd=3", "--timeout=10s")
	cmd.Env = []string{"HOME=/tmp/home", "USER=agent12345", "HTTPS_PROXY=" + proxy.URL}
	cmd.ExtraFiles = []*os.File{output}
	var stderr, stdout bytes.Buffer
	cmd.Stderr, cmd.Stdout = &stderr, &stdout
	err = cmd.Run()
	output.Close()
	if err == nil || ctx.Err() != nil || cmd.ProcessState == nil || cmd.ProcessState.ExitCode() != 1 ||
		!strings.Contains(stderr.String(), "control proxy returned HTTP 403") ||
		!strings.Contains(stderr.String(), "cleanup=closed") {
		log.Fatal("expected one control proxy denial and cleanup")
	}
	if attempts.Load() != 1 || unexpected.Load() {
		log.Fatal("unexpected listener, destination or attempt count")
	}
	data, err := io.ReadAll(private)
	if err != nil || len(data) > 0 || stdout.Len() != 0 || strings.Contains(stderr.String(), "://") {
		log.Fatal("unexpected output on denial")
	}
	log.Print("single control proxy denial, no approval, no extra TCP listener")
}
