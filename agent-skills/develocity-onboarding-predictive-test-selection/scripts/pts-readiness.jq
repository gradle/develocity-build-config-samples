# Turns a simulation-performance response (scripts/pts-simulation.sh) into one line per test task:
# its numbers, and what PTS will do for it.
#
#   scripts/pts-simulation.sh <server> <project> | jq -r -f scripts/pts-readiness.jq
#
# What the lines mean is in references/simulator.md.

def num: if type == "number" then (if isnan then null else . end) else null end;
def pct: if num == null then "-" else (. * 1000 | round / 10 | tostring) + "%" end;
def duration: if num == null then "-" elif . < 60000 then (. / 1000 | round | tostring) + " s"
  else (. / 60000 * 10 | round / 10 | tostring) + " min" end;
def ratio(a; b): if (b | num // 0) > 0 then (a | num // 0) / b else null end;
def band(mean_ms):
  if mean_ms < 60000 then 0.99
  elif mean_ms < 300000 then 0.98
  elif mean_ms < 600000 then 0.95
  else 0.90 end;

def counts_known: (.totalTaskFailures | num) != null and (.selectedTaskFailures | num) != null;
def total_time: [.serialTimeSavings, .unavoidableTime, .insufficientDataTime] | map(num // 0) | add;

(["project", "target", "builds", "mean", "task failures", "caught", "band", "test failures caught",
  "savings", "insufficient data", "PTS activity"] | @tsv),
((.content // [])
  | sort_by(-(.buildsWithPTSSimulated // 0))[]
  | .serialTimeSavingsPercent |= num
  | .meanExecutionDurationMs |= (num // 0)
  | total_time as $total
  | ratio(.selectedTaskFailures; .totalTaskFailures) as $caught
  | ratio(.insufficientDataTime; $total) as $insufficient
  | band(.meanExecutionDurationMs) as $band
  | (if (.buildsWithPTSSimulated // 0) == 0 then "none yet: no simulated builds"
     elif (.targetExecutionsWithInputCaptureIssues // 0) > 0 then "fix first: \(.targetExecutionsWithInputCaptureIssues) runs without file fingerprints"
     elif $total == 0 then "none yet: no test time recorded"
     elif $insufficient > 0.10 then "little yet: \($insufficient | pct) of test time in classes with too little history"
     elif (.serialTimeSavingsPercent // 0) < 0.10 then "selects tests; little to gain"
     else "selects tests" end)
    # Missed failures are reported whatever the line above says.
    + (if counts_known | not then "; failure counts missing"
       elif .totalTaskFailures > 0 and $caught < $band then "; missed failures: \(.selectedTaskFailures)/\(.totalTaskFailures) caught, band \($band | pct)"
       else "" end) as $activity
  | [.project, .target, .buildsWithPTSSimulated, (.meanExecutionDurationMs | duration),
     "\(.selectedTaskFailures)/\(.totalTaskFailures)", ($caught | pct), ($band | pct),
     (ratio(.selectedClassFailures; .totalClassFailures) | pct),
     (.serialTimeSavingsPercent | pct), ($insufficient | pct), $activity]
  | @tsv)
