# Working on this tree

`docs/reference/test_mk7.3/RULES.md` is the general rule set and
`docs/reference/test_mk7.3/docs/METHODOLOGY.md` the general method.
This file is what is specific to building a single server, and it is
mostly a record of what is known to go wrong — some of it inherited
from the two projects this one stands on, some of it specific to the
seam between a Mach kernel and a BSD personality.

The short version. **Run it, then check the lineage agrees.** The code
decides; donors corroborate. That rule comes from the Lite2 tree and
every serious error recorded there came from doing those in the other
order.

---

## 1. The three questions, in order

Every change answers these before it is written:

1. **Is it a hack?** Code whose correctness depends on something not
   guaranteed by the language, the ABI or the hardware specification.
   Old-fashioned, verbose or slow is not a hack. A documented hardware
   workaround is not a hack. The test is "is this guaranteed to work",
   not "is this pretty".

2. **Would splicing have been more canonical?** Could the result be
   reached by adding to a file one of our three trees already has, or
   by combining what two donors agree on and writing it in the idiom of
   the directory it lands in? A wholesale import is the last resort.

3. **Is the existing code sound?** This governs both. Carrying a hack
   forward because it is ours is the wrong trade.

A fourth question is specific to this project and sits beside the
second:

4. **Which side of the seam is this?** Mach-facing code follows OSFMK's
   conventions; personality code follows 4.4BSD's. A change that
   crosses the seam in one file is usually two changes.

---

## 2. What is known to go wrong

These are inherited findings. They cost the two upstream projects real
time and none of them is discoverable from the code.

### Verdicts written before reading

Five batches of the Lite2 tree's audit were marked complete with
commits unopened, grouped by resemblance. Every time this was caught,
the skipped commits held something.

**No commit gets a verdict unopened. Resemblance between two commits is
not evidence about either.**

### Counts written without running them

Fourteen figures in the Lite2 tree's commit messages and documents did
not reproduce. One came from a grep that *was* run and returned numbers
whose arithmetic was visibly impossible.

> **A figure in a note is a measurement. Run it against the tree the
> note will ship in, say what command produced it, and check that the
> arithmetic closes.**

### Citations without a date

Thirteen citations in the Lite2 tree named a tree with no release, or
named a modern tree in a context that reads as a contemporary.

This project has a sharper version of the same trap, because **XNU is
28 branches of one codebase**. "XNU does it this way" is not a
citation. `rel/xnu-124` and `main` are a quarter-century apart and the
code in between was rewritten more than once.

### Instrument errors reported as findings

Three times in the Lite2 tree a broken check was reported as a defect
in the thing under test: `lorder` "returned 0" when it was not on
`PATH`; `delay(10000)` "crashed the guest" when QEMU had hit its
timeout; "the GDT register reads the wrong base" when the grep had
matched SeaBIOS's SMM dump.

**When a check reports something surprising, suspect the check first.**

### The sandbox can kill its own tool call

`pkill -f qemu-system-i386` matches the shell running the command.
Match on the process name, remembering Linux truncates it to fifteen
characters: `pkill -x qemu-system-i38`. `RULES.md` §8 has the rest.

### Done means evidenced

Added 31 October 2026, from published guidance on agentic coding
(Anthropic's Claude Code best practices; Spotify's account of its
background coding agents; practitioners' logs of what goes wrong
unsupervised) and from this tree's own record. The recurring failures
are a claim of success with nothing run, a "done" with no evidence per
requirement, a TODO left in committed code, and a change that breaks
what depends on it. This tree has had each: the reviewer's claims that
Lite2's `sigreturn` takes its argument, that `mmap` held a vnode
reference, and that `/dev/zero` goes through the device pager were all
wrong, and each was caught only by reading the source or running it.

- **"Done" is the output of `docs/tools/regress/regress.sh`**, run on
  the tree as committed, not a sentence. A report says which step ran
  and the line it found. A step that was not run is said not to have
  been run.
- **A check that must always happen is a script, not a memory.** If a
  rule keeps being missed, it goes in the script (or a hook), not in
  more emphasis here.
- **Review is by someone who did not write the code**, against the
  written plan and this tree's rules, and told to report only what
  affects correctness and to skip style: a reviewer asked to find
  problems will always find something, and fixing all of it adds
  layers for cases that cannot happen. Its claims are data until read
  against the source or run (see "Verdicts written before reading").
- **A fuzz run is not a review.** 5,000 hostile `mmap` calls passed
  while a private map of the console followed by `fork()` hung the
  machine, and only an independent second look found it. For anything
  that holds a resource (a mapping, a port, a vnode), test it across
  `fork`, `exec` and exit as well as with hostile arguments.
- **Plan in read-only mode first** and put the plan to the maintainer
  when it is expensive to redo; wrong assumptions surface before they
  are code.
- **After two failed corrections, start again** from a fresh prompt
  or a fresh clone that folds in what was learned. A third patch on a
  conversation that already holds two failed ones mostly repeats them.
- **Keep what survives a context reset in files.** The rules are here,
  the roadmap is `docs/roadmap.md`, the choices are in
  `docs/deferred.md`; a session that has to rebuild them from memory
  will drop some.

---

## 3. The precedent method

`docs/provenance/precedent.md` has the rule. In practice, for this
tree:

1. **Our own three trees, and related structures inside them.** OSFMK's
   `mach_services/servers/netname.c` is a complete worked OSF server.
   Its `bootstrap/bootstrap.template` already names `startup` and
   documents its arguments. Look in all of it first.
2. **OSFMK 6.1**, kernel and the 1,254 pages in `doc/`.
3. **Rhapsody.**
4. **XNU, oldest tag first.**
5. **Ours.**

### The papers are specifications, not donors

Patience's *Redirecting System Calls in Mach 3.0* (USENIX Mach III,
1993, pp. 57–74) and Lepreau et al.'s *In-Kernel Servers on Mach 3.0*
(same proceedings) describe the two mechanisms this project
implements. Implementing from them is legitimate and intended.

But **a paper settles what to build, not whose line to write.** After
reading Patience §4, the question of how to spell the dispatch in this
tree's idiom is still open and still answered by the search order.

### Unprecedented behaviour is put to the maintainer by itself

The hard rule in `docs/provenance/precedent.md`, "Every claim names a
tree and a release", point 4: behaviour with no precedent is named,
with the alternatives that have one, and confirmed by the maintainer
separately from the code. Its worked case is step 5 of Tier 1 item 2
(0153): a first draft invented a way to tell when a thread could be
changed, four delivery threads, a retry every 10 ms that gave up after
30 s, and a 512-entry queue, all on the strength of a misreading of
`thread_abort_safely`. A precedent audit replaced most of it with
OSF's own recipe and OSF/1 AD's one-second retry, and the maintainer
decided what the sources left open, one question at a time.

### Read the donor before designing anything

The rule the Lite2 tree records as "broken more often than any other
rule in this file". Its worked case: three approaches to moving
`KERNBASE` were designed and argued before anyone read what NetBSD
1.0's `locore.s` actually does, which was smaller than all three.

**Before designing an approach, read the donor's version of the same
file end to end.** Not grep for the symbol — read the file.

This project's standing instance: before designing anything about the
syscall path, read `lites/server/serv/ux_syscall.c` and
`osfmk7.3/.../i386/i386_rpc.c` in full. The second is 608 lines and
already contains the collocated call path.

### Source from this tree first, and check the guard is needed

Two rules that failed together in the Lite2 tree often enough to belong
together.

**First**, the order above was skipped three times running and each
time one of that tree's own ports already had the answer.

**Second**, a donor's version often carries a guard the tree's own
version lacks. Before taking it, **grep this tree for the condition
before importing the guard against it.** A donor's extra line is
evidence that the condition occurs in *their* tree.

### The 1993 merge has an analogue here

In `sys/i386`, Berkeley took NetBSD's changes into their own port in
June 1993, so "NetBSD 1.0 writes it this way" is not independent
confirmation in that directory.

**This project has the same problem, in both directions.** XNU's
`osfmk/` *is* OSFMK 7.3 carried forward — the same text, not a
relative. And its revision history says so: HISTORY blocks name the OSF
streams (`mk6`, `nmk15`, `cnmk_shared`, `is_shared`, `colo_shared`).

So XNU agreeing with `osfmk7.3/` is usually not corroboration; it is
the same line, later. Where a claim rests on XNU alone, say so, and
check whether the file's HISTORY shows it predates Apple.

### The donors' apparently redundant details are usually load-bearing

Three times in one Lite2 session a detail that looked like belt and
braces turned out to be the thing that works. **Ask why they would have
written that.** It has paid better than reasoning about what ought to
work.

The standing example here is Patience's own: he tried plain
`catch_exception_raise` first and rejected it for three reasons that
are not obvious until stated. Anyone designing this path from first
principles would have built the version he discarded.

---

## 4. The checks that actually find things

### Did the code reach the binary?

A false `#if` deletes code with no error and no warning. `nm` is how
you tell — `T` is defined here, `U` is referenced and needs linking.

OSFMK's own trap is worse than a plain `#if`: `osfmk7.3/.../i386/asm.h`
carries both a.out and ELF conventions and selects on
`__NO_UNDERSCORES__`, and `ALIGN` is defined inside `#ifdef ASSEMBLER`.
Both looked like source bugs and were configuration.

### Does the arithmetic close?

Before publishing any count, check the numbers are consistent with each
other.

### Did the server actually get the message?

The standing instrument for this project. A syscall that does not
arrive looks identical to one that arrives and is mishandled. Before
concluding the exception path is wrong, confirm the port is registered
and an adjacent exception does arrive.

`RULES.md` 1.5: **trust positives, distrust negatives.** "The server
received nothing" is weak evidence until the instrument is proved.

### Does the kernel get further?

	grep -m1 'v=' /tmp/q.log       # the first exception
	grep -A14 'v=0d' /tmp/q.log    # full register state

`v=0d e=0010` is a general protection fault against selector 0x10;
`v=0e` with `CR2` is a page fault and `CR2` is the address.

### Is the failure the same every time?

**Run it three times and compare before reasoning about it.** On a
non-deterministic failure every value in a chain of argument must come
from a single stopped guest: stop once, read everything, then
continue.  Assembling an argument from values captured in separate
runs is how `nmartin0/test_mk7.3` `dev` concluded that a stack slot
was being corrupted between two adjacent instructions, which is
impossible, and lost three rounds to it.  The `splx` panic that
prompted that rule is fixed, but the rule is general.

### Reading guest memory: the segment base, and where the rule bends

OSFMK relocates the kernel by segmentation, base `0xC0000000`, so a
link address from `nm` is a segment offset and not a linear address.
Three facts, each measured on this branch:

- **Breakpoints need the linear address.** `break *0xc0159e38`, not
  `break *0x159e38`.  A breakpoint at the low address never fires, and
  that reads exactly like "the kernel never gets there".
- **Registers are segment offsets too.**  `$esp` of `0x1c9ff4` is
  linear `0xc01c9ff4`.  Read a stack with `x/8xw $esp + 0xc0000000`.
- **Low addresses are readable early in boot and not later, and this
  is the trap.**  `dev`'s `DEBUGGING.md` says memory reads "work at
  either address, since both map to the same physical page".  That is
  true while the low identity mapping is still up and false once the
  kernel's own page tables replace it.  Measured in one run, same
  binary:

	stopped in parse_multiboot      stopped in a timer interrupt
	0xc01d6e4c -> 0x1ff03b          0xc01c9ff4 -> 0x154d87
	0x001d6e4c -> 0x1ff03b          0x001c9ff4 -> Cannot access memory

  A rule that works when you first try it and stops working later is
  worse than no rule: the failure arrives as "Cannot access memory"
  and looks like a corrupt pointer.  **Always add the base.**

### Which gdb facilities work against the QEMU stub

**Watchpoints work; prefer them.**  `commands` blocks attached to a
watchpoint run reliably, which makes them scriptable:

	watch *(int *)0xc01e0a08 if (*(int *)0xc01e0a08 > 8)
	continue

That instrument found the `hardclock` defect in one run, after a
disassembly search for writers had missed it -- the poisoning write is
an ordinary `mov` to a stack slot, which no grep for the variable's
address would ever show.

**Scripted PC breakpoints are unreliable here.**  Two symptoms seen
this session, same kernel: a breakpoint set at a linear address fired
but arrived as `Program received signal SIGTRAP` at the *low* address,
unattributed, so its `commands` block never ran; and a second attempt
reported `Cannot execute this command while the target is running`.
The mechanism was not pinned down and is not worth the time, because
a watchpoint answers the same questions.  If a PC stop is unavoidable,
read the result by hand rather than from a `commands` block.

### Tail calls hide the caller

GCC compiles a trailing `splx(s);` into `jmp splx`, so at `splx` the
return address on the stack belongs to the caller's *caller*.  On this
branch `[esp]` at `splx` was inside `thread_hold`, which is tempting
to read as "`thread_hold` called `splx`".  It did not;
`install_special_handler` tail-jumped and left the frame in place.
The same shape makes `-d exec` block adjacency misleading: blocks
logged next to each other may be a tail jump or a fallthrough, not a
call.

To identify a caller, read `[esp]` at the callee's entry, map it with
`nm`, then **disassemble that address** and check it is a return site
from a `call`, and a call to what.  The instruction at a return
address is the one *after* the call.

### Is the hardware doing what you think?

For anything timing- or hardware-shaped, a stub under QEMU settles it
in minutes where reasoning does not.

### Slow is not hung, and under TCG it may not be the guest at all

Run QEMU with `-icount shift=auto` when the guest does device I/O and
there is no KVM.  Without it, this kernel takes device interrupts
seconds late.  Measured with the IDE boot disk: QEMU had each sector
ready, and raised IRQ 14, at once; the guest took the interrupt 2 to 7
seconds later, in every case traced, and in the one examined closely
only just after a timer interrupt it had also been holding off.  `info
irq` in the monitor, 30 seconds into the boot: 35 IDE interrupts
without `-icount` (26 with single-threaded TCG), 507 with it.  `dev`'s
floppy boot took 34 minutes, about 26 seconds per read, for what looks
like the same reason, which it recorded as "the environment" without
finding it.

The likely mechanism, which fits every measurement but has not been
proved in QEMU's source: the kernel's idle loop never halts.
`idle_thread_continue()` alternates `splx(s)` and `splsched()`, so
interrupts are enabled only from the `sti` at the end of `set_spl` to
the `cli` at the start of the next `splclock` -- a few instructions,
the first of them in `sti`'s one-instruction shadow.  Real hardware
takes a pending interrupt as soon as the shadow ends.  TCG only checks
at points where it leaves translated code, and the window can pass
without one.  `-icount` makes TCG stop to account for time often
enough to catch it.  `kern/sched_prim.c` has OSF's own hook for a
halting idle loop, `machine_idle()` under `POWER_SAVE`, defined for no
i386 configuration; `docs/deferred.md` §2 holds it.

Two symptoms to recognise: a disk or floppy boot that "hangs" at a
different place each time it is sampled, and an IRQ counter in `info
irq` that rises far more slowly than the device was asked to work.

---

## 5. Delivery

**Check the patch's commit count before handing it over.**

	git format-patch <base>..HEAD --stdout > p.patch
	grep -c '^From ' p.patch      # must equal:
	git rev-list --count <base>..HEAD

The maintainer applies with `git am`, which re-commits with new SHAs.
Local originals then look unmerged and land in the next patch as
duplicates. This happened on six consecutive deliveries of the Lite2
tree.

**Dry-run on a fresh clone, and build in it.** A patch that applies and
does not build is worse than no patch.

The checks before a patch is offered are `docs/tools/regress/regress.sh`
(one step at a time is allowed: `sh regress.sh probe`). It needs the
sandbox and test directories its header lists, and it takes about
forty minutes. Its minimum check count (`MIN_CHECKS`) is raised when
the probe gains checks.

---

## 6. Commit messages

The ones that have held up say four things:

- **what was wrong**, concretely, with file and line
- **what was measured**, with the command or the numbers
- **what was declined and why** — the alternative donor, the larger
  change, and the options this one was chosen from. A reader should be
  able to see the choice, not just the result
- **what this does NOT do**, which is usually the most useful part

The last matters most here because almost nothing has run. "It compiles
and the symbols resolve" is not "it works", and the difference belongs
in the message rather than being discovered later.

When a commit corrects an earlier one, say which and say what the
earlier one got right.

The documents and the history divide the work between them.
`docs/provenance/verdicts.md` records what happened to each of `dev`'s
131 commits, including the ones that take nothing. The history records
why each line that landed is the way it is. Neither substitutes for the
other.

---

## 6a. What the first build taught

Three instrument errors, all mine, all in one session.  They are listed
because the pattern is the same each time and it is the pattern this
file exists to catch.

**`grep -m1` on a conditional config file.**  Checking `Buildconf` for
`ELF_CC_EXEC_PREFIX` returned the general line at 118 and appeared to
contradict the claim.  The i386-on-Linux override is at 152.  A config
file written as a cascade cannot be checked with a first-match grep.

**Reading `rc=0` as success.**  A test of whether `object_base` could
be redirected returned 0 and produced a two-line log saying "No such
directory: ../obj/at386".  The build never started.  The headers
counted afterwards were left from an earlier run.

**Counting a diagnostic by its quoted source text.**  `grep -c
'IN_KERNEL definition'` reported 8 after the fix, because
`-Wtraditional` warns *about* the `#error` line and quotes it.  The
directive was dead.  Grep for the diagnostic class, not for text that
appears in the source.

**Reading past the evidence.**  The costliest of the four.  A proof
that `PMAP_NULL` and `(vm_offset_t)NULL` generate identical code
printed, in its own output:

	call  __x86.get_pc_thunk.ax
	addl  $_GLOBAL_OFFSET_TABLE_, %eax

That is PIC, in a kernel.  It was used to settle the question it was
run for and never read for what else it said.  The kernel built, linked
with zero undefined symbols, and could not run.  Cost: a config pushed
to the branch that produces a dead kernel.

The rule it suggests: **when a check prints more than it was asked,
read the rest.**

And one destructive error: a scratch `rm -rf "$REPO/osfmk/export"`
deleted 240 vendor files.  `docs/provenance/pristine.md` records it.

## 6b. A build that links is not a build that runs

Adding compiler flags as the compiler demands them finds everything
that blocks the build and nothing that breaks the runtime.  `-fno-pic`
is the worked case: no build error ever points at it, and without it
the kernel faults 15,377 times before its first line of output.

**Boot it before believing the configuration is complete.**

## 7. Standing facts worth not rediscovering

- **Patience's mechanisms are already in OSFMK 7.3.** `EXC_SYSCALL`
  = 7 and `EXC_MACH_SYSCALL` = 8 in `mach/exception.h`;
  `EXCEPTION_DEFAULT` 1, `EXCEPTION_STATE` 2, `EXCEPTION_STATE_IDENTITY`
  3; `catch_exception_raise_state` in 9 files;
  `thread_set_exception_ports` in 19; `mach_msg_overwrite` in 20;
  `vm_read_overwrite` in 14; `vm_remap` in 20. Measured by `grep -rl`
  against `osfmk7.3/osfmk`.
- **`THREAD_STATE_SYSCALL` is not.** i386 has flavours 1, 2, 3, 5 and
  8 only (`mach/i386/thread_status.h`). It is the one kernel addition
  the design needs and no donor has it.
- **The collocation API is in 7.3**: `mach_subsystem_create`,
  `mach_port_allocate_subsystem`, `rpc_subsystem`, `routine_descriptor`,
  `mig_stub_routine`, `thread_activation_create`, 5–17 files each. The
  i386 kernel side is `i386/i386_rpc.c` (608 lines) and
  `i386/machine_rpc.h` (225), where `call_exc_serv()` does the
  side-call to a collocated server.
- **OSFMK 7.3 has no `mach_init` server.** Bootstrapping is
  `bootstrap.conf`, read by the bootstrap task, three lines by default:
  `name_server`, `default_pager`, `startup`. `mach_init.c` in `libmach`
  is the per-task library initialiser, a different thing with the same
  name.
- **`bootstrap.template` names our target.** It calls the OSF/1 server
  "conventionally called `startup`" and documents its arguments: `-s`
  single-user, `-a` prompt for root device, and a root filesystem name.
- **Path resolution in `bootstrap.conf`**: a relative path is taken
  from the directory holding the file; a path starting with `/` but not
  `/dev/` from `/dev/boot_device/`; `/dev/` names a Mach device.
- **The device interface is 12 routines**, subsystem 2800, in
  `device/device.defs`. The async request/reply pairs are separate
  (`device_request.defs`, `device_reply.defs`), and there is a trap
  fast path at −94 to −99 with `io_done_queue_wait`. Lites uses the
  synchronous path.
- **Lites declares `subsystem bsd_1 101000`**, with 68 routines.
- **Lites is 79% unchanged from 4.4BSD-Lite2** across 88 shared files.
  The serverisation is concentrated in `vfs_bio.c` (13% similar),
  `tty_subr.c` (14%), `kern_xxx.c` (30%), `init_main.c` (35%),
  `uipc_syscalls.c` (40%), `ufs_ihash.c` (39%), `nfs_serv.c` (42%).
- **Two traps Utah recorded, since measured** (`docs/status.md`, "The
  two Utah traps, measured": the first fires, the second does not). The
  OSF/1 server put its `uthread` on the service thread's stack at a
  constant offset, assuming a fixed-size C-threads stack; and BSD
  service routines do their own `copyin`/`copyout`, so generated stubs
  that also copy move every argument twice. Both apply to Lites by
  inheritance.
