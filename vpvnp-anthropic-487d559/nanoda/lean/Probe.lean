import LtsChallenge
import LtsBridgeMain
import Statement
import Solution
import PermChallenge
open Lean

#eval show CoreM Unit from do
  let env ← getEnv
  let mut tot := 0; let mut nonint := 0; let mut unsafeN := 0; let mut partialN := 0
  let mut partialNonint := 0; let mut axs : Array Name := #[]; let mut partEx : Array Name := #[]
  for (n, c) in env.constants.toList do
    tot := tot + 1
    if !n.isInternal then nonint := nonint + 1
    if c.isUnsafe then unsafeN := unsafeN + 1
    if c.isPartial then
      partialN := partialN + 1
      if !n.isInternal then partialNonint := partialNonint + 1
      if partEx.size < 15 then partEx := partEx.push n
    if let .axiomInfo v := c then axs := axs.push (if v.isUnsafe then n.appendAfter " (unsafe)" else n)
  IO.println s!"PROBE constanten={tot} niet-intern={nonint} unsafe={unsafeN} partial={partialN} partial-niet-intern={partialNonint}"
  IO.println s!"PROBE modules={env.header.moduleNames.size}"
  IO.println s!"PROBE axiomas ({axs.size}): {axs.qsort (·.toString < ·.toString)}"
  IO.println s!"PROBE partial-voorbeelden: {partEx}"
