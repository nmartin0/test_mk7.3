#!/bin/sh
# regress.sh [STEP ...] -- the checks for the noemulator server, in one place.
#
# Steps (all of them, in this order, when none is named):
#   build     both servers (with and without the emulator) build, 0 errors
#   probe     docs/tools/noemuprobe in exec and nosys modes: no failed check, and
#             at least $MIN_CHECKS checks ran
#   ctrlc     single-user sh: Ctrl-C ends a loop, a sleep and a child; a trap runs
#   dynamic   NetBSD's dynamically linked true and false run
#   fuzz      5,000 hostile mmap/munmap/mprotect calls from a child kill nothing
#   sockfuzz  5,000 hostile bind/connect/sendto/recvfrom/setsockopt/getsockopt/
#             utimes calls from a child kill nothing; sockets still carry data
#   emulator  the server WITH the emulator still runs 20 loops of cat|sort|wc
#
# Exits 0 only if every step run passed.  The point is that "done" is this
# script's output, not a claim: it prints what it checked and the line it found.
#
# Needs the sandbox of docs/tools/mksandbox.sh, a NetBSD root tree in $N/root
# (docs/tools/mklitesroot.sh), the servers default_pager and name_server in
# $N/srv (and $E/srv for the emulator step), tesseract, python3 with PIL, a host
# gcc and binutils for i386.  One step at a time: they share the disk image.
#
# Paths (override in the environment):
#   REPO   this tree                       default: the tree this file is in
#   SB     where the sandboxes live        default: /tmp/sb
#   B      build sandbox                   default: $SB/w46
#   N      noemulator test directory       default: $SB/ne2
#   E      emulator test directory         default: $SB/emu2
#   NBMAKEFS  path to nbmakefs             default: found under $SB
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=${REPO:-$(cd "$HERE/../../.." && pwd)}; SB=${SB:-/tmp/sb}
B=${B:-$SB/w46}; N=${N:-$SB/ne2}; E=${E:-$SB/emu2}
MIN_CHECKS=${MIN_CHECKS:-303}
T=$(mktemp -d); trap 'rm -rf "${T:?}"' EXIT
export REPO
REALHOME=$HOME
if [ -z "${NBMAKEFS:-}" ]; then
	for f in "$REALHOME/.cache/osfmk/netbsd/tools/bin/nbmakefs" "$REPO/nbtools/bin/nbmakefs" "$SB"/*/nbtools/bin/nbmakefs; do
		[ -x "$f" ] && NBMAKEFS=$f && break
	done
fi
if [ -z "${NBMAKEFS:-}" ] || [ ! -x "$NBMAKEFS" ]; then
	echo "no nbmakefs: run docs/tools/mknbmakefs.sh, or set NBMAKEFS=<path>" >&2; exit 2
fi
SRV=startup.Lites.1.1.u3.STD+WS+osfmach3+noemulator
FAILED=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; FAILED=1; }
want() {	# want DESC FILE PATTERN -- PATTERN found in FILE
	if grep -a -q -- "$3" "$2"; then pass "$1"; else fail "$1 (no \"$3\" in $2)"; fi
}

disk() {	# disk DIR CONF [emulator] -- make the boot disk; fails if it was not made (a stale disk would test the wrong server)
	d=$1; conf=$2; shift 2
	rm -f "$d/s.img"
	( cd "$REPO" && ROOT_TREE=$N/root ROOT_MB=120 PAGING_MB=64 BOOTSTRAP_CONF=$conf NBMAKEFS=$NBMAKEFS \
	  sh docs/tools/mkbootdisk.sh "$d/s.img" "$d/srv/default_pager" "$d/srv/name_server" "$d/srv/startup" "$@" ) > "$d/mk.log" 2>&1
	[ -s "$d/s.img" ] || { echo "boot disk not made, see $d/mk.log:"; tail -3 "$d/mk.log"; return 1; }
}
boot() {	# boot DIR SCRIPT [serial] -- boot, run the script, screenshots into DIR/o
	d=$1; s=$2; rm -rf "${d:?}/o"; mkdir -p "$d/o"
	if [ "${3:-}" = serial ]; then QARGS="-serial file:$d/o/serial.txt"; export QARGS; else unset QARGS; fi
	( cd "$REPO" && python3 "$HERE/drive.py" "$d/o" "$B" "$d/s.img" "$s" ) > /dev/null 2>&1 || true
}
ocr() { tesseract "$1" - 2>/dev/null; }
useserver() { cp "$B/obj/at386/lites/STD+WS+osfmach3+noemulator/server/$SRV" "$N/srv/startup"; }

step_build() {
	export HOME="$B/home" USER=root SHELL=/bin/sh
	set +u; . "$REPO/set_ode_path.sh"; set -u; PATH="$B/ode-sandbox/tools/at386_linux/bin:$PATH"
	for c in STD+WS+osfmach3 STD+WS+osfmach3+noemulator; do
		( cd "$REPO/osfmk/src" && build -here lites LITES_CONFIG=$c ) > "$B/regress-$c.log" 2>&1; rc=$?
		errs=$(grep -c '\*\*\* Error' "$B/regress-$c.log")
		if [ $rc -eq 0 ] && [ "$errs" = 0 ]; then pass "build $c"; else fail "build $c (exit $rc, $errs errors, $B/regress-$c.log)"; fi
	done
}

step_probe() {
	sh "$REPO/docs/tools/noemuprobe/mkprobe.sh" "$T/probe.aout" > "$T/mkprobe.log" 2>&1 || { fail "probe builds (see mkprobe.sh)"; return; }
	useserver
	for m in exec nosys; do
		cp "$T/probe.aout" "$N/root/root/$m"; chmod 755 "$N/root/root/$m"
		printf 'default_pager default_pager hd0b\nname_server name_server\nstartup startup -i /root/%s hd0a\n' "$m" > "$N/conf.$m"
		printf 'sleep 60\nshot end\n' > "$T/script.$m"
		disk "$N" "$N/conf.$m" || { fail "probe $m: no boot disk"; continue; }; boot "$N" "$T/script.$m" serial
		line=$(grep -a 'summary:' "$N/o/serial.txt" | tail -1)
		n=$(echo "$line" | sed -n 's/.*summary: \([0-9]*\) ok, 0 failed.*/\1/p')
		if [ -n "$n" ] && [ "$n" -ge "$MIN_CHECKS" ]; then pass "probe $m: $line"; else fail "probe $m: \"$line\" (need 0 failed, at least $MIN_CHECKS ok)"; fi
	done
}

step_ctrlc() {
	useserver
	printf 'default_pager default_pager hd0b\nname_server name_server\nstartup startup -s hd0a\n' > "$N/conf.single"
	cat > "$T/script.ctrlc" <<'E'
sleep 40
type \n
sleep 3
type sleep 30\n
sleep 3
key ctrl-c
sleep 3
type i=0; while :; do i=1; done\n
sleep 4
key ctrl-c
sleep 4
type /bin/sh -c 'while :; do :; done'\n
sleep 4
key ctrl-c
sleep 4
type echo ALL $?; trap 'echo caught' 2; sleep 5; echo after\n
sleep 2
key ctrl-c
sleep 6
shot e
E
	disk "$N" "$N/conf.single" || { fail "ctrlc: no boot disk"; return; }; boot "$N" "$T/script.ctrlc"
	ocr "$N/o/e.png" > "$T/ctrlc.txt"
	want "ctrlc: the shell is alive and the last Ctrl-C reports 130" "$T/ctrlc.txt" "ALL 130"
	want "ctrlc: the trap ran" "$T/ctrlc.txt" "caught"
}

step_dynamic() {
	useserver
	cat > "$T/script.dyn" <<'E'
sleep 40
type \n
sleep 8
type vt100\n
sleep 6
type /usr/bin/true && echo DYN-TRUE-OK\n
sleep 15
type /usr/bin/false || echo DYN-FALSE-OK\n
sleep 15
shot e
E
	disk "$N" "$N/conf.single" || { fail "dynamic: no boot disk"; return; }; boot "$N" "$T/script.dyn"
	ocr "$N/o/e.png" > "$T/dyn.txt"
	want "dynamic: /usr/bin/true" "$T/dyn.txt" "DYN-TRUE-OK"
	want "dynamic: /usr/bin/false" "$T/dyn.txt" "DYN-FALSE-OK"
}

step_fuzz() {
	useserver
	sh "$REPO/docs/tools/noemuprobe/mkprobe.sh" "$T/fuzz.aout" "$HERE/fuzz.c" > "$T/mkfuzz.log" 2>&1 || { fail "fuzz builds"; return; }
	cp "$T/fuzz.aout" "$N/root/root/fuzz"; chmod 755 "$N/root/root/fuzz"
	printf 'default_pager default_pager hd0b\nname_server name_server\nstartup startup -i /root/fuzz hd0a\n' > "$N/conf.fuzz"
	printf 'sleep 500\nshot end\n' > "$T/script.fuzz"
	disk "$N" "$N/conf.fuzz" || { fail "fuzz: no boot disk"; return; }; boot "$N" "$T/script.fuzz" serial
	grep -a 'FUZZ' "$N/o/serial.txt" | tail -2
	want "fuzz: the child finished with status 0" "$N/o/serial.txt" "FUZZ child status 0"
	want "fuzz: no result outside the expected errors" "$N/o/serial.txt" "other 0"
}

step_sockfuzz() {
	useserver
	sh "$REPO/docs/tools/noemuprobe/mkprobe.sh" "$T/sfuzz.aout" "$HERE/sockfuzz.c" > "$T/mksfuzz.log" 2>&1 || { fail "sockfuzz builds"; return; }
	cp "$T/sfuzz.aout" "$N/root/root/sockfuzz"; chmod 755 "$N/root/root/sockfuzz"
	printf 'default_pager default_pager hd0b\nname_server name_server\nstartup startup -i /root/sockfuzz hd0a\n' > "$N/conf.sockfuzz"
	printf 'sleep 300\nshot end\n' > "$T/script.sockfuzz"
	disk "$N" "$N/conf.sockfuzz" || { fail "sockfuzz: no boot disk"; return; }; boot "$N" "$T/script.sockfuzz" serial
	grep -a 'FUZZ' "$N/o/serial.txt" | tail -3
	want "sockfuzz: the child finished with status 0" "$N/o/serial.txt" "FUZZ child status 0"
	want "sockfuzz: sockets still carry data afterwards" "$N/o/serial.txt" "data ok"
}

step_emulator() {
	O=$B/obj/at386/lites/STD+WS+osfmach3
	cp "$O/server/startup.Lites.1.1.u3.STD+WS+osfmach3" "$E/srv/startup"; cp "$O/emulator/emulator.Lites.1.1.u3" "$E/srv/emulator"
	printf 'default_pager default_pager hd0b\nname_server name_server\nstartup startup\n' > "$E/conf"
	cat > "$T/script.emu" <<'E'
sleep 200
type root\n
sleep 8
type vt100\n
sleep 10
type sh\n
sleep 3
type i=0; while [ $i -lt 20 ]; do cat /etc/* 2>/dev/null | sort | wc -l; i=`expr $i + 1`; done | uniq -c; echo HOLD-OK\n
sleep 240
shot a
E
	disk "$E" "$E/conf" "$E/srv/emulator" || { fail "emulator: no boot disk"; return; }; boot "$E" "$T/script.emu"
	ocr "$E/o/a.png" > "$T/emu.txt"
	want "emulator: 20 loops, then HOLD-OK" "$T/emu.txt" "HOLD-OK"
}

[ $# -gt 0 ] || set -- build probe ctrlc dynamic fuzz sockfuzz emulator
for s in "$@"; do
	echo "== $s"
	case $s in build|probe|ctrlc|dynamic|fuzz|sockfuzz|emulator) step_$s ;; *) echo "unknown step $s"; exit 2 ;; esac
done
if [ $FAILED -eq 0 ]; then echo "ALL PASSED"; else echo "SOMETHING FAILED"; fi
exit $FAILED
