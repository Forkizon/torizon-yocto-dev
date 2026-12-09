# Investigating a failed build

When a build fails, find the root cause before proposing a fix. The last lines
of the console are usually a symptom (`ERROR: Task ... failed`), not the cause.
Do not rerun the build hoping it passes, and do not clean sstate/tmp as a first
step.

## 1. Find the latest build log

Every `bitbake` run writes its whole console output to:

```
/workdir/build-<MACHINE>/tmp/log/cooker/<MACHINE>/console-latest.log   # symlink to the newest run
/workdir/build-<MACHINE>/tmp/log/cooker/<MACHINE>/<DATETIME>.log       # older runs
```

If the machine is unknown, take the newest across all build dirs:

```
ls -t /workdir/build-*/tmp/log/cooker/*/console-latest.log | head -1
```

If `tmp/` is not there, ask BitBake where it is:
`build.xsh -m <MACHINE> bitbake-getvar --value LOG_DIR`.

## 2. Find the failing tasks

```
grep -nE '^(ERROR|WARNING):' <console-latest.log>
grep -n  'Logfile of failure stored in' <console-latest.log>
grep -n  'Summary:' -A5 <console-latest.log>
```

Each failed task names its own log, e.g.
`ERROR: Logfile of failure stored in: .../temp/log.do_compile.12345`.
Several tasks can fail: start with the first one in time, the later ones are
often consequences of it. Errors without a task log (parse errors, missing
`PROVIDES`, `Nothing PROVIDES`, layer/config errors) have their cause in the
console log itself: read the lines around them.

## 3. Read the task log

The task log is in the recipe's `WORKDIR`:

```
<WORKDIR>/temp/log.do_<task>        # symlink to the latest run of the task
<WORKDIR>/temp/run.do_<task>        # the exact script that was run
```

`WORKDIR` of a recipe: `build.xsh -m <MACHINE> bitbake-getvar -r <recipe> --value WORKDIR`.

Do not stop at the end of the log. Search it for the first real error:

```
grep -nE 'error:|Error [0-9]+|fatal|undefined reference|No such file|not found|cannot|FAILED|Traceback' <log.do_task>
```

Then read the context around the first hit (`sed -n '<start>,<end>p'`). Compiler
and linker logs have the cause above the `make: *** Error` line; Python
tracebacks have it at the bottom of the traceback.

## 4. Find out why

Tie the error to something that changed or is configured:

- the recipe, its bbappends and the layer that provides them:
  `build.xsh bitbake-layers show-recipes <recipe>`, `show-appends`
- the value of a variable involved: `build.xsh bitbake-getvar -r <recipe> <VAR>`,
  where it was set: `build.xsh "bitbake -e <recipe> | grep -B20 '^<VAR>='"`
- patches that do not apply (`do_patch`): the patch file and the source version
  (`PV`, `SRCREV`)
- fetch failures (`do_fetch`): the URL, `SRCREV`, network/mirror; check
  `/workdir/downloads` for a partial file
- recent changes in the layers: `git log` in the layer, or the `local-search`
  MCP tools over the layers and their history
- `do_rootfs`/`do_image*`: missing or conflicting packages, file conflicts,
  size limits; the console log names the package

To confirm, rerun only the failing task:
`build.xsh -m <MACHINE> bitbake -c <task> -f <recipe>`.

## 5. Report

Tell the user:

- the failing recipe and task, and the log path
- the exact error lines (quoted, short)
- the root cause and the evidence for it
- the proposed fix, made in a bbappend or a layer the user owns, never in
  `/workdir/layers` (see SKILL.md)

If the cause is not clear from the logs, say so and what you checked, rather
than guessing.
