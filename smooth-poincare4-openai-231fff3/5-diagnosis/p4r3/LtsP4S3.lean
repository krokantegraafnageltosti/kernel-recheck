import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Formuleringen voor KernelAudit (eigen), per vorm. -/
def LtsP4S3.Fun.{v} : Prop := @PoincareConjecture.SmoothConjectureFor.{v} = @LtsP4.SmoothConjectureFor.{v}
def LtsP4S3.Iff.{v} : Prop := PoincareConjecture.SmoothConjectureFor.{v} 4 ↔ LtsP4.SmoothConjectureFor.{v} 4
