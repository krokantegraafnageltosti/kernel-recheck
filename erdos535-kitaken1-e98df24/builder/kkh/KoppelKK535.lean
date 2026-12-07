import Lts535K
import Erdos535

/-!
Koppeling zonder omzetting: de drie stellingen van KitaKen1/erdos535-equal-pairwise-gcds @ e98df24
tegen de eigen kopie `Lts535K` van de formulering (formal-conjectures 9097e2f). Elke stelling
wordt letterlijk als bewijsterm gebruikt; Lean moet de definities van KitaKen1 tegen die van de
kopie openvouwen. Geen tactieken, geen hulpstellingen.
-/

namespace KoppelKK535

theorem strong : Lts535K.StatementStrong := @Erdos535.erdos_535.variants.sunflower_strong

theorem main : Lts535K.Statement := @Erdos535.erdos_535

theorem first : Lts535K.StatementFirst := @Erdos535.erdos_535.variants.first_open_case

end KoppelKK535

set_option pp.universes true in
#check @KoppelKK535.strong
set_option pp.universes true in
#check @KoppelKK535.main
set_option pp.universes true in
#check @KoppelKK535.first
#print axioms KoppelKK535.strong
#print axioms KoppelKK535.main
#print axioms KoppelKK535.first
#print axioms Erdos535.erdos_535.variants.sunflower_strong
#print axioms Erdos535.erdos_535
#print axioms Erdos535.erdos_535.variants.first_open_case
