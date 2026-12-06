import LtsUniv
universe u v
def A (n : Nat) : Prop := ∀ (M : Type u), Nonempty M → n = n
theorem tA : A 4 := fun _ _ => rfl
theorem bad : (type_of% @tA) = A.{u} 4 := rfl
#lts_univ tA
#lts_univ bad
theorem good : (type_of% @tA.{u}) = A.{u} 4 := rfl
#lts_univ good
theorem tegen : (type_of% @tA.{u}) = A.{v} 4 := rfl
