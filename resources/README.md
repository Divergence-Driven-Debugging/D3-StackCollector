# Traces d'exemple

- `model/` : un petit programme Python qui produit les 16 types d'entrée d'une trace D3.
- `d3-model.json` : sa trace, collectée avec l'agent (`DAP_SCOPE=project`, avec les affectations).
- `model-v2/` et `d3-model-v2.json` : le même programme modifié (`evens(5)` au lieu de `evens(4)`)
  et sa trace, pour comparer deux exécutions qui divergent (`D3DivergenceAnalysis`).

Dans les traces, les chemins absolus de la machine de collecte sont remplacés par `/path/to/d3`.

Les tests de `StackCollector-Model-Tests` reconstruisent le modèle objet (`D3TraceModel`) à partir
de ces traces et les comparent ; ceux de `StackCollector-WebAPI-Tests` les servent par le serveur D3.
