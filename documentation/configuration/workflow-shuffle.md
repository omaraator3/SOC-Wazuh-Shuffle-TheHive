# Workflow wazuh-to-thehive

Branche basse : `rule.level < 8`. Branche haute : `rule.level > 7`.
Observable `ip` ajoute si `data.srcip` n'est pas vide.

Correction a appliquer : un noeud de depart `Reception` commun aux deux branches
(la branche haute est ignoree tant que le noeud bas sert de depart).
