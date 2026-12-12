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
	var unexpected, auto atomic.Bool
	proxy := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		attempts.Add(1)
		want := "controlplane.tailscale.com:443"
		if auto.Load() {
			want = "relay.example.org:443"
		}
		if listeners() != 1 || r.Method != "CONNECT" || r.Host != want || r.Header.Get("X-Relay-Token") != "" {
			unexpected.Store(true)
		}
		w.WriteHeader(http.StatusForbidden)
	}))
	defer proxy.Close()
	for _, mint := range []bool{false, true} {
		auto.Store(mint)
		for _, trial := range []bool{false, true} {
			attempts.Store(0)
			checkDenial(proxy.URL, trial, mint)
			if attempts.Load() != 1 || unexpected.Load() {
				log.Fatal("unexpected listener, destination or attempt count")
			}
		}
	}
	log.Print("single control proxy denial per run, no approval, no extra TCP listener")
}

func checkDenial(proxyURL string, trial, mint bool) {
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	private, output, err := os.Pipe()
	if err != nil {
		log.Fatal(err)
	}
	defer private.Close()
	cmd := exec.CommandContext(ctx, "/fixtures/bin/tailscaled", "userspace", "--approval-fd=3", "--timeout=10s")
	if mint {
		cmd.Args = append(cmd.Args, "--profile=relay", "--control-relay-auto-mint=wss://relay.example.org")
	} else {
		cmd.Args = append(cmd.Args, "--profile=standard")
	}
	if trial {
		cmd.Args = append(cmd.Args, "--trial", "--timings")
	}
	cmd.Env = []string{"HOME=/tmp/home", "USER=agent12345", "HTTPS_PROXY=" + proxyURL}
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
	if trial != strings.Contains(stderr.String(), "timing event=cleanup elapsed_ms=") ||
		strings.Contains(stderr.String(), "event=approval-url") ||
		strings.Contains(stderr.String(), "event=map-fresh") {
		log.Fatal("unexpected session timing after denial")
	}
	dirs, err := os.ReadDir("/tmp")
	if err != nil {
		log.Fatal(err)
	}
	for _, d := range dirs {
		if strings.HasPrefix(d.Name(), "tailscaled-session-") {
			log.Fatal("session directory retained")
		}
	}
	data, err := io.ReadAll(private)
	if err != nil || len(data) > 0 || stdout.Len() != 0 || strings.Contains(stderr.String(), "://") {
		log.Fatal("unexpected output on denial")
	}
}
