# Interactive mode

A skill runs interactive unless the request says otherwise (`Interactive: no`, non-interactive), e.g. when another agent or a script runs it.

When not interactive, never ask the user or wait for an answer. Wherever a step would ask or let the user choose, take the answer the skill's own *Interactive mode* section gives for that step, else the recommended one, and say in the pull request description what was decided that way. When a required input without a default is missing, stop before changing anything and list the missing inputs.

Run builds, checks and API calls without waiting for agreement. Nothing leaves the machine: commit on a new local branch, show the result and stop, as `pull-request.md` says.
