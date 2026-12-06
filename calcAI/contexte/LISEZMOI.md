# contexte

Chaque fichier `.md` de ce dossier (sauf celui-ci) est ajouté aux consignes de
l'IA de la calculatrice, après `host/system_prompt.md`, dans l'ordre des noms.
Le serveur les relit **avant chaque question** : tu modifies, tu ajoutes ou tu
retires un fichier, la question suivante en tient compte, sans relancer.

Ce sont des notes (un résumé de cours, des consignes de réponse...). Les
contraintes d'écran de `system_prompt.md` restent prioritaires : pas de gras,
pas de Markdown, ASCII, 400 caractères.

Les `.md` de ce dossier ne sont jamais commités : ils restent sur ce PC.
