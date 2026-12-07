# Deux calculatrices, deux IA : le format commun

Deux calculatrices, chacune branchée en USB à son PC, chacune avec son IA
(Claude d'un côté, Codex de l'autre). Chaque calculatrice peut afficher la
discussion de l'autre, **en lecture seule**.

La seule chose que les deux côtés doivent partager, c'est **le format du
journal**. Le reste (calculatrice, câble, IA) peut être complètement différent
d'un côté à l'autre.

## La règle

- Chaque PC écrit **sa** conversation dans **son** fichier, par exemple
  `claude.jsonl` ou `codex.jsonl`.
- Chaque PC lit le fichier de l'autre et **n'y écrit jamais**.
- Les fichiers passent par un partage réseau Windows **en lecture seule** :
  chacun partage le dossier où il écrit, et l'autre n'a que le droit de lire.

## Le journal (JSON Lines, UTF-8)

Une ligne par message. On ajoute toujours à la fin du fichier, on ne réécrit
jamais une ligne. Chaque ligne est écrite d'un seul coup, terminée par `\n`.

```json
{"v": 1, "from": "codex", "kind": "q", "text": "c quoi un masque /24", "ts": "2026-12-03T10:25:00"}
{"v": 1, "from": "codex", "kind": "a", "text": "255.255.255.0 : 254 adresses utilisables.", "ts": "2026-12-03T10:25:04"}
{"v": 1, "from": "codex", "kind": "new", "text": "", "ts": "2026-12-03T10:26:10"}
```

| Champ | Contenu |
|---|---|
| `v` | Version du format : `1` |
| `from` | Nom du côté qui écrit (`claude`, `codex`…) |
| `kind` | `q` question, `a` réponse, `err` erreur, `new` nouvelle discussion, `msg` texte injecté par la personne (pas par l'IA) |
| `text` | Le texte, accents permis : chaque côté le convertit pour son écran |
| `ts` | Heure locale, ISO 8601 |

- La question est écrite dès qu'elle est posée. La réponse est écrite **en
  entier** quand elle est finie, pas mot à mot.
- Une réponse annulée est écrite avec ` [annule]` à la fin.
- Un texte injecté (`tools/inject.py`) est une ligne `msg` : on l'affiche
  précédé de `[Texte]`, et l'IA de ce côté le reçoit avec la question suivante.
- Le lecteur ignore les lignes qu'il ne comprend pas, et attend qu'une ligne
  soit complète (terminée par `\n`) avant de la lire.

Côté Casio, tout est déjà fait dans `host/calcia_server.py` :

```powershell
python host\calcia_server.py --me claude --peer \\PC-DE-L-AUTRE\partage\codex.jsonl
```

## Le battement de cœur (`<nom>.alive`)

À côté du journal, chaque serveur **réécrit** toutes les 5 secondes un petit
fichier `<nom>.alive` (par exemple `codex.alive`), d'une seule ligne :

```json
{"v": 1, "from": "codex", "seq": 42, "calc": true, "stopped": false, "ts": "2026-12-03T10:25:00"}
```

| Champ | Contenu |
|---|---|
| `seq` | Compteur augmenté à chaque battement |
| `calc` | `true` si la calculatrice de ce côté est connectée |
| `stopped` | `true` dans le dernier battement, écrit quand le serveur se ferme |

Le lecteur ne regarde pas l'heure écrite dans le fichier, car les deux PC n'ont
pas forcément la même. Il regarde **si le fichier a changé** : s'il a changé
depuis moins de 20 secondes, l'autre est vivant. La première lecture sert
seulement de référence, pour qu'un vieux fichier laissé par un serveur arrêté
ne passe jamais pour « en ligne ».

État affiché sur la calculatrice : `attente` (jamais vu), `PC seul` (serveur
sans calculatrice), `en ligne`, `hors ligne` (vu, puis plus rien).

## Côté TI-83 Premium CE Edition Python

Ce n'est pas une Casio : l'add-in `CalcIA.g1a` et gint ne marchent pas dessus.
Il faut un autre programme sur la calculatrice et un autre lien USB. Le
journal, lui, reste le même.

**Le Python de la calculatrice ne peut pas parler au PC par l'USB.** Comme sur
la Casio, il faut un programme natif.

### Piste 1 : programme en C, la calculatrice devient un port COM

- Outil : la toolchain C de la communauté, [CE C/C++ Toolchain](https://ce-programming.github.io/toolchain/)
  (CEdev).
- Sa bibliothèque [`srldrvce`](https://ce-programming.github.io/toolchain/libraries/srldrvce.html)
  sait faire passer la calculatrice pour un **périphérique série USB**. Sur le
  PC, elle apparaît comme un port COM, qu'un script Python lit avec `pyserial`.
  C'est l'équivalent de gint/fxlink côté Casio.
- Pièges connus :
  - TI bloque les programmes natifs depuis l'OS 5.5. Pour les lancer, il faut
    [arTIfiCE](https://yvantt.github.io/arTIfiCE/), qui ne marche que sur
    certaines versions de l'OS. D'après son site, la v3 ne marche que sur
    l'OS 5.8.5, et la v2 jusqu'à l'OS 5.8.4. On ne peut pas revenir à un OS plus
    ancien. **Vérifie d'abord la version** : `2nde` `+` (mém), puis `1:À propos`.
  - Le pilote de TI Connect CE peut empêcher Windows de voir la calculatrice
    comme port COM ([Cemetech](https://www.cemetech.net/forum/viewtopic.php?p=285337)).

### Piste 2 : sans programme natif (si l'OS est trop récent)

Un programme TI-Basic range la question dans une variable (`Str1`). Le PC lit
et écrit les variables de la calculatrice par le protocole de transfert de
TI Connect CE (par exemple avec libticalcs/TILP), puis range la réponse dans
`Str2`. C'est moins fluide : pas de flux en direct, et il faut relancer le
programme pour lire la réponse. Cette piste est à valider sur la vraie
calculatrice.

## Deux partages réseau, en lecture seule

```
 PC Claude : casio_poc\calcAI\partage\claude.jsonl  ── lu par ──►  serveur Codex ──USB──► TI
 PC Codex  : C:\calcia_partage\codex.jsonl   ── lu par ──►  serveur Claude ──USB──► Casio
```

Chacun partage **son** dossier, en lecture seule, avec un compte dédié pour
l'autre. Ce qu'on reçoit de l'autre n'est recopié nulle part : le serveur lit
son fichier par le réseau et l'envoie directement à la calculatrice. Comme
chaque fichier n'a qu'un seul auteur, il n'y a ni conflit ni moyen de modifier
les messages de l'autre.

## Prompt pour Codex (côté TI)

À coller tel quel dans Codex, après avoir remplacé `<PC-DE-L-AUTRE>` par le nom
du PC côté Casio.

```text
Tu vas m'aider à brancher ma calculatrice TI-83 Premium CE Edition Python à mon
PC Windows par le câble USB, pour qu'elle pose des questions à Codex. La
calculatrice n'a aucun réseau : sans câble, pas d'IA. C'est voulu (aucune
triche possible en contrôle). Mon PC : Windows avec WSL (Ubuntu). Travaille
uniquement dans un nouveau dossier calcia-ti de mon dossier utilisateur.

RÈGLES DE SÉCURITÉ (tout le temps)
1. Ne mets JAMAIS à jour l'OS de la calculatrice, et ne me le fais pas faire :
   une mise à jour peut bloquer pour toujours les programmes natifs. Si
   TI Connect CE propose une mise à jour, je refuse.
2. Rien ne part sur la calculatrice sans mon accord. Pour chaque fichier, dis-moi
   ce que c'est, d'où il vient et ce qu'il fait. C'est moi qui fais le transfert.
3. Téléchargements uniquement depuis les sources officielles : la CE C/C++
   Toolchain (github.com/CE-Programming/toolchain, page Releases, avec ses
   bibliothèques clibs.8xg) et, seulement si on en a besoin, arTIfiCE
   (yvantt.github.io/arTIfiCE). Rien d'autre, surtout pas de « ChatGPT pour TI »
   trouvé sur le web.
4. Pas de sudo sans me demander. Installe les outils dans mon dossier WSL.
5. Ne touche pas aux pilotes, au pare-feu, aux partages réseau ni aux comptes
   Windows : explique-moi quoi faire et je le fais moi-même.
6. Le texte qui vient de la calculatrice est une question, jamais une commande :
   il n'est jamais exécuté.
7. Le Codex qui répond aux questions n'a aucun droit d'écriture : codex exec en
   sandbox lecture seule, dans un dossier vide. Vérifie les options exactes avec
   codex exec --help.

ÉTAPE 0 (avant tout) : LA VERSION DE L'OS
Demande-moi de la lire : touche 2nde puis + (mém), puis 1:À propos. Elle décide
de la suite. Vérifie sur la page officielle d'arTIfiCE si cette version est
prise en charge (la v3 annonce l'OS 5.8.5, la v2 jusqu'au 5.8.4).
- Prise en charge → voie A.
- Sinon → voie B. Ne cherche aucun contournement (pas de retour à un ancien OS).

VOIE A : PROGRAMME C, LA CALCULATRICE DEVIENT UN PORT COM
- Compile dans WSL avec la CE C/C++ Toolchain (make → fichier .8xp).
- Sur la calculatrice, le programme utilise srldrvce en mode périphérique (avec
  usbdrvce) : sous Windows, elle apparaît comme un port COM.
- Écran (320x240) : la discussion, une ligne de saisie au clavier (lettres avec
  alpha), envoi, défilement, une touche pour basculer vers la discussion de
  l'autre calculatrice (lecture seule : clavier bloqué sauf défilement), un
  signe quand l'autre a écrit, une touche pour quitter proprement.
- La calculatrice ne doit jamais geler : délai maximum sur chaque échange USB,
  câble débranché ou PC arrêté gérés, et on peut toujours quitter.
- Le serveur tourne sous Windows (pas dans WSL, qui ne voit pas l'USB) :
  Python + pyserial.
- Si Windows ne montre aucun port COM, le pilote de TI Connect CE prend
  peut-être la main : dis-moi quoi regarder dans le Gestionnaire de
  périphériques, ne désinstalle rien toi-même.

VOIE B : SANS PROGRAMME NATIF
Un programme TI-Basic range la question dans Str1. Le serveur lit et écrit les
variables de la calculatrice par le câble (protocole de TI Connect CE, par
exemple avec libticalcs/TILP), demande à Codex, et range la réponse dans Str2.
Vérifie d'abord sur la vraie calculatrice que le PC arrive à lire Str1. Si ça ne
marche pas, dis-le-moi au lieu de bricoler.

LE SERVEUR (Windows, Python)
- Pose la question à Codex (codex exec) et renvoie la réponse à la calculatrice.
  Réponses courtes : 1 à 4 phrases, 400 caractères maximum, ASCII seulement, pas
  de Markdown, maths en ASCII (x^2, sqrt(x)). La discussion continue d'une
  question à l'autre, avec une touche pour en commencer une nouvelle.
- Écris chaque message dans mon journal C:\calcia_partage\codex.jsonl (format
  ci-dessous). Ce dossier est hors de tout dépôt git ; je le partagerai sur le
  réseau en lecture seule.
- Lis, sans jamais y écrire, le journal de l'autre calculatrice :
  \\<PC-DE-L-AUTRE>\casio_poc\calcAI\partage\claude.jsonl, toutes les secondes, et
  envoie ses messages à la calculatrice pour la vue en lecture seule.
- Battement de cœur : toutes les 5 secondes, réécris en entier
  C:\calcia_partage\codex.alive avec une seule ligne
  {"v": 1, "from": "codex", "seq": N, "calc": true|false, "stopped": false, "ts": "ISO 8601"}
  (seq augmente à chaque fois ; calc = ma calculatrice est connectée). En
  fermant le serveur, écris-le une dernière fois avec "stopped": true.
- Lis aussi le sien : \\<PC-DE-L-AUTRE>\casio_poc\calcAI\partage\claude.alive. Ne te
  fie pas à son heure (nos horloges diffèrent) : l'autre est vivant si le
  fichier a CHANGÉ depuis moins de 20 secondes (la toute première lecture sert
  seulement de référence). Affiche son état UNIQUEMENT dans la vue de l'autre
  (jamais dans ma propre discussion) :
  « attente » (jamais vu), « PC seul » (calc à false), « en ligne », « hors
  ligne » (vu puis plus rien, ou stopped).
- Un mode test sans calculatrice (--console). Pas de faux messages : la vue de
  l'autre montre « En attente de l'autre calculatrice... » tant qu'il n'est pas
  là.

FORMAT DU JOURNAL (commun avec l'autre calculatrice, à respecter exactement)
JSON Lines UTF-8, une ligne par message, ajout en fin de fichier uniquement,
chaque ligne écrite d'un seul coup avec son \n final :
{"v": 1, "from": "codex", "kind": "q", "text": "...", "ts": "2026-12-03T10:25:00"}
- kind : q question (écrite dès qu'elle est posée), a réponse (écrite en entier
  quand elle est finie, avec " [annule]" à la fin si elle est annulée),
  err erreur, new nouvelle discussion.
- En lecture : ignore les lignes invalides ou inconnues, et n'utilise une ligne
  qu'une fois son \n final arrivé.

POUR COMMENCER
Fais l'étape 0, puis propose-moi ton plan avant d'écrire du code. Avant chaque
étape risquée (installation, transfert sur la calculatrice, jailbreak), arrête-
toi et demande-moi.
```

## Rattraper les mises à jour

Si Codex a démarré avec le prompt principal ci-dessus, colle-lui **dans la même
discussion**, une par une et dans l'ordre, les mises à jour ci-dessous. Pour
chacune, il présente d'abord ce qu'il va changer ; tu valides, puis tu passes à
la suivante.

1. Mise à jour 1 : battement de cœur, plus de faux messages.
2. Mise à jour 2 : textes injectés (`msg`), historique au démarrage, zoom.
3. Mise à jour 3 : dossier `banner`.
4. Mise à jour 4 : touche pour réafficher les bannières, bannières lues par
   l'IA seulement sur demande, saisie gardée en quittant.
5. Mise à jour 5 : consignes de l'IA dans un fichier `system_prompt.md`.
6. Mise à jour 6 : mon journal a changé de dossier (`calcAI\partage`).

Plus simple, pour tout rattraper d'un coup : le
[cahier des charges complet](#cahier-des-charges-complet-pour-codex-toutes-les-fonctions)
en fin de page. Codex compare avec ce qu'il a déjà fait et n'ajoute que ce qui
manque.

## Mise à jour 1 pour Codex (battement de cœur)

À coller dans la même discussion Codex, après avoir remplacé `<PC-DE-L-AUTRE>`
par le nom du PC côté Casio.

```text
MISE À JOUR du projet calcia-ti. Deux changements, tout le reste (règles de
sécurité, format du journal, voies A/B) ne bouge pas.

1. NOUVEAU : LE BATTEMENT DE CŒUR (savoir si l'autre est vraiment là)
   - Toutes les 5 secondes, réécris en entier C:\calcia_partage\codex.alive,
     une seule ligne :
     {"v": 1, "from": "codex", "seq": N, "calc": true|false, "stopped": false, "ts": "ISO 8601"}
     seq augmente de 1 à chaque fois. calc = true si ma TI est connectée au
     serveur, false sinon.
   - Quand le serveur se ferme (même par Ctrl+C), écris-le une dernière fois
     avec "stopped": true.
   - Lis celui de l'autre, sans jamais y écrire :
     \<PC-DE-L-AUTRE>\casio_poc\calcAI\partage\claude.alive
   - Ne te fie PAS à son champ ts : nos deux horloges ne sont pas réglées
     pareil. L'autre est vivant si le CONTENU du fichier a changé depuis moins
     de 20 secondes, mesuré avec ton horloge à toi. La toute première lecture
     sert seulement de référence : un vieux fichier laissé par un serveur
     planté ne doit jamais afficher « en ligne ».
   - États à afficher, UNIQUEMENT dans la vue de l'autre calculatrice (jamais
     dans ma propre discussion) :
       attente    : jamais vu (fichier absent ou jamais changé)
       PC seul    : vivant, calc = false
       en ligne   : vivant, calc = true
       hors ligne : il était vivant, puis plus de changement depuis 20 s,
                    ou "stopped": true
   - Dans ma propre discussion, seul un petit signe indique qu'il a écrit un
     nouveau message.

2. SUPPRIMÉ : AUCUN FAUX MESSAGE DE TEST
   Pas de faux journal ni de faux messages de l'autre. Tant qu'il n'a rien
   écrit, sa vue affiche seulement « En attente de l'autre calculatrice... ».
   Tout ce qui s'affiche dans sa vue doit venir de son vrai fichier.

Montre-moi ce que tu changes avant de le faire.
```

## Mise à jour 2 pour Codex (zoom, historique, texte injecté)

À coller dans la même discussion Codex, après la première mise à jour.

```text
MISE À JOUR 2 du projet calcia-ti. Trois ajouts, le reste ne bouge pas.

1. NOUVEAU TYPE DE LIGNE DANS LES JOURNAUX : "msg"
   {"v": 1, "from": "...", "kind": "msg", "text": "...", "ts": "ISO 8601"}
   C'est un texte injecté par la personne, pas une réponse de l'IA.
   - Dans la vue de l'autre calculatrice, affiche-le précédé de « [Texte] ».
     S'il dépasse 1200 caractères, coupe-le à l'écran avec « [...] ».
   - Ajoute-moi un script inject.py qui ajoute une ligne "msg" à MON journal
     C:\calcia_partage\codex.jsonl (texte en argument, ou --file fichier.txt,
     100 000 caractères maximum). Il refuse d'écrire ailleurs que sur ce PC.
   - Mon serveur le voit arriver (il relit mon journal chaque seconde),
     l'affiche sur ma TI (après la réponse en cours, jamais au milieu), et
     donne à Codex tous les textes injectés depuis la dernière nouvelle
     discussion, avec ma question suivante.

2. HISTORIQUE AU DÉMARRAGE
   Quand ma TI se connecte, affiche d'abord la fin de MON journal (environ
   3000 caractères : questions, réponses, textes injectés), puis une ligne
   « --- HH:MM --- », puis la discussion continue normalement.

3. ZOOM (si la voie A le permet)
   Une touche fait tourner trois tailles de texte : normal, plus petit, encore
   plus petit, pour voir plus de lignes à l'écran. Si ce n'est pas possible
   sur la TI, dis-le-moi au lieu de bricoler.

Montre-moi ce que tu changes avant de le faire.
```

## Mise à jour 3 pour Codex (dossier banner)

À coller dans la même discussion Codex, après la mise à jour 2.

```text
MISE À JOUR 3 du projet calcia-ti : le dossier banner. Le reste ne bouge pas.

1. Crée un dossier C:\calcia-ti\banner, vide au départ. J'y mettrai moi-même
   les .txt que je veux voir au début de chaque discussion (l'autre PC a son
   propre dossier banner, avec ses propres textes).

2. Au début de CHAQUE nouvelle discussion (touche nouvelle discussion, ou
   démarrage du serveur sans discussion Codex en cours) :
   pour chaque fichier .txt du dossier banner, dans l'ordre des noms,
   ajoute une ligne "msg" à mon journal codex.jsonl :
   {"v": 1, "from": "codex", "kind": "msg", "text": "<contenu>", "src": "banner", "ts": "ISO 8601"}
   Les autres fichiers (.md, etc.) sont ignorés, un .txt vide aussi.

3. En direct : pendant que le serveur tourne, regarde le dossier chaque
   seconde. Un nouveau .txt qui apparaît est injecté tout de suite de la même
   façon (attends que sa taille ne bouge plus d'une seconde à l'autre, pour
   ne pas lire un fichier à moitié écrit). Un fichier supprimé puis remis
   compte comme nouveau.

4. Ces textes s'affichent sur ma TI précédés de « [Texte] » (jamais au milieu
   d'une réponse en cours), et Codex les reçoit avec ma question suivante.
   Les .txt de banner ne vont jamais dans un dépôt git.

5. La discussion de ma TI avec Codex continue d'un démarrage du serveur à
   l'autre (garde l'identifiant de session Codex dans un fichier), jusqu'à la
   touche nouvelle discussion. Codex tourne dans un dossier à part, hors de
   tout dépôt, pour ne voir aucun autre projet de mon PC.

Montre-moi ce que tu changes avant de le faire.
```

## Mise à jour 4 pour Codex (bannières à la demande, saisie gardée)

À coller dans la même discussion Codex, après la mise à jour 3.

```text
MISE À JOUR 4 du projet calcia-ti. Trois changements, le reste ne bouge pas.

1. LES BANNIÈRES NE SONT PLUS DONNÉES À CODEX (ceci remplace le point 4 de
   la mise à jour 3)
   - Les textes du dossier banner (lignes "msg" avec "src": "banner") sont
     seulement AFFICHÉS sur ma TI, précédés de « [Texte] ».
   - Codex ne les reçoit pas, SAUF si ma question parle de « bannière » ou
     « banner » (accents et majuscules ignorés). Dans ce cas seulement,
     relis le dossier banner tel qu'il est à ce moment-là et donne à Codex,
     avec la question, le contenu de chaque .txt précédé de son nom de
     fichier. S'il est vide, dis-lui que le dossier est vide.
   - Les textes de inject.py (lignes "msg" SANS "src": "banner") restent
     donnés à Codex avec la question suivante, comme avant.

2. UNE TOUCHE POUR RÉAFFICHER LES BANNIÈRES
   Choisis une touche libre de la TI. Elle demande au serveur de réinjecter
   tous les .txt du dossier banner dans la discussion en cours, SANS en
   commencer une nouvelle. Si le dossier est vide, affiche
   « [Bannieres: dossier banner vide] ». La touche d'envoi reste la même.

3. LA SAISIE EST GARDÉE QUAND JE QUITTE LE PROGRAMME
   Si je quitte le programme de la TI en ayant commencé à taper une
   question, la ligne en cours n'est pas perdue : quand je relance le
   programme, elle revient dans la ligne de saisie (seulement si je n'ai
   rien retapé entre-temps). Garde-la côté calculatrice si c'est possible
   sans risque, sinon côté serveur.

Montre-moi ce que tu changes avant de le faire.
```

## Mise à jour 5 pour Codex (consignes dans un fichier)

À coller dans la même discussion Codex, après la mise à jour 4.

```text
MISE À JOUR 5 du projet calcia-ti : les consignes de Codex dans un fichier.
Le reste ne bouge pas.

1. Mets les consignes que Codex reçoit pour répondre sur ma TI (réponses
   courtes, ASCII, pas de Markdown, etc.) dans un fichier texte à part :
   C:\calcia-ti\system_prompt.md, au lieu de les écrire dans le code.

2. Le serveur relit ce fichier AVANT CHAQUE QUESTION : si je le modifie, la
   question suivante en tient compte, sans relancer le serveur.

3. Si le fichier est absent ou vide, le serveur reprend des consignes par
   défaut écrites dans le code, et l'affiche dans son terminal. Codex ne doit
   jamais se retrouver sans consignes.

4. Ce fichier ne contient que des consignes : jamais de mot de passe, de clé
   ou de chemin privé.

Montre-moi ce que tu changes avant de le faire.
```

## Mise à jour 6 pour Codex (nouveau chemin du journal)

À coller dans la même discussion Codex, après la mise à jour 5.

```text
MISE À JOUR 6 du projet calcia-ti : le journal de l'autre PC a changé de
dossier. Rien d'autre ne bouge.

1. Le journal et le battement de cœur de l'autre côté sont maintenant dans un
   sous-dossier calcAI :
     \\<PC-DE-L-AUTRE>\casio_poc\calcAI\partage\claude.jsonl
     \\<PC-DE-L-AUTRE>\casio_poc\calcAI\partage\claude.alive
   (avant : \\<PC-DE-L-AUTRE>\casio_poc\partage\...). Mets à jour ce chemin
   là où le serveur le lit (option, config ou commande de lancement).

2. Toujours en lecture seule : n'écris jamais sur ce partage.

3. Si le fichier est introuvable, le serveur l'affiche dans son terminal et
   continue d'attendre, comme avant.

Montre-moi ce que tu changes avant de le faire.
```

## Cahier des charges complet pour Codex (toutes les fonctions)

Toutes les fonctions de CalcIA, adaptées au clavier de la TI-83 Premium CE (pas
de touches F1 à F6 : ce sont les 5 touches du haut, plus 2nde). À coller dans
Codex après avoir remplacé `<PC-DE-L-AUTRE>` par le nom du PC côté Casio. Il
sert pour rattraper toutes les mises à jour d'un coup, ou pour vérifier qu'il ne
manque rien.

```text
CALCIA POUR TI-83 PREMIUM CE : CAHIER DES CHARGES COMPLET

Voici TOUTES les fonctions que doit avoir le projet calcia-ti, pour qu'il fasse
exactement la même chose que la version Casio. Beaucoup existent déjà grâce aux
mises à jour 1 à 5.

COMMENT PROCÉDER
1. Compare cette liste avec ce qui existe déjà dans calcia-ti, et donne-moi
   un tableau : fait / à moitié / manquant.
2. Ensuite, un point à la fois : montre-moi ce que tu vas changer, attends mon
   accord, puis fais-le. Ne casse jamais ce qui marche déjà.
3. Les règles de sécurité du premier prompt restent valables : pas de mise à
   jour de l'OS, rien sur la calculatrice sans mon accord (c'est moi qui fais
   le transfert), téléchargements officiels uniquement, pas de sudo, pas de
   pilotes, de pare-feu ni de partages réseau touchés, le texte de la calc
   n'est jamais exécuté, et le Codex qui répond n'a aucun droit d'écriture.

A. LES TOUCHES SUR LA TI
La Casio a des touches F1 à F6 ; sur la TI, ce sont les 5 touches du haut.
- f(x)     (= F1) : AIDE. Écran d'aide sur plusieurs pages qui liste toutes les
             touches ci-dessous ; flèches pour changer de page, annul pour
             sortir.
- fenêtre  (= F2) : ZOOM. Trois tailles de texte en boucle : normal → petit
             → très petit. Plus de colonnes et de lignes à l'écran. La taille
             s'affiche dans la barre du haut.
- zoom     (= F3) : VIDÉO. Copie de l'écran de la TI vers une fenêtre sur le PC,
             on/off. Si c'est trop lent par le câble, envoie une image
             seulement quand l'écran change. Si ce n'est pas faisable, dis-le
             et passe.
- trace    (= F4) : VUE DE L'AUTRE. Affiche la discussion de l'autre
             calculatrice, en lecture seule : clavier bloqué sauf défilement.
             trace ou annul pour revenir à ma discussion.
- graphe   (= F5) : NOUVELLE DISCUSSION. Efface l'écran et repart de zéro,
             avec une IA qui oublie la discussion d'avant.
- 2nde puis graphe (= F6) : BANNIÈRES. Réaffiche dans la discussion en cours
             les textes du dossier banner (voir E), sans en commencer une
             nouvelle.
- alpha    : mode de saisie, en boucle : abc → ABC → 123. Le mode s'affiche
             dans la barre du haut.
- 2nde     : la touche suivante seulement (autre casse, ou lettre en 123).
- entrer   : envoyer la question.
- suppr    : effacer un caractère.
- annul    : effacer la ligne. Pendant une réponse : ANNULER la réponse.
- ← →      : déplacer le curseur dans la ligne.
- ↑ ↓      : faire défiler la discussion (avec 2nde avant : par 5 lignes).
- 2nde puis mode (quitter) : QUITTER proprement. La ligne en cours de saisie
             est envoyée au PC avant de quitter, et le PC la renvoie quand je
             relance le programme : je retrouve ce que j'étais en train
             d'écrire.
Si une de ces touches est déjà prise par la TI ou par la toolchain, propose-moi
une autre touche au lieu de forcer.

B. L'ÉCRAN
- En haut, une barre : le nom (CalcIA), l'état du PC (PC? quand pas de
  serveur, OK quand connecté), le mode de saisie, le zoom, et une * quand
  l'autre calculatrice a écrit un nouveau message.
- Au milieu, la discussion. En bas, la ligne de saisie.
- Question et réponse BIEN SÉPARÉES :
      > ma question

      Codex: la reponse...
  (la question, une ligne vide, puis la réponse précédée du nom de l'IA).
  Pareil partout : pendant que la réponse arrive, dans l'historique, et dans
  la vue de l'autre, où ses réponses s'affichent avec "Claude: ". Le nom vient
  du champ "from" du journal, avec une majuscule. Fais-le côté serveur si
  possible, pour ne pas recompiler le programme de la TI.
- La réponse s'affiche au fur et à mesure qu'elle arrive.
- Texte ASCII seulement : le serveur convertit les accents (é → e) et les
  symboles (² → ^2, √ → sqrt, ≤ → <=) avant de l'envoyer.

C. LA LIAISON USB (ne jamais geler)
- Délai maximum sur chaque échange. La calculatrice ne reste jamais bloquée,
  et on peut toujours quitter.
- Câble débranché puis rebranché : la liaison se rétablit TOUTE SEULE, sans
  nouvelle discussion et sans relancer. Un message coincé au moment du
  débranchement est jeté (sur la Casio, c'était le bug : la calc restait sur
  « PC? » jusqu'à une nouvelle discussion).
- Serveur arrêté pendant une réponse : la calc affiche [PC redemarre] et
  repart quand le serveur revient.
- À chaque connexion, le serveur renvoie à la calc : l'historique, la ligne
  en cours de saisie, puis la vue de l'autre.

D. L'HISTORIQUE
- Au démarrage, la calc reçoit la fin de ma discussion (environ les 3000
  derniers caractères de mon journal), puis une ligne --- HH:MM --- : je
  reprends là où je m'étais arrêté.
- L'IA garde SA discussion d'un démarrage du serveur à l'autre, jusqu'à la
  touche nouvelle discussion : enregistre l'identifiant de session dans un
  fichier, et reprends-la au démarrage. Si la reprise échoue, repars sur une
  session neuve au lieu de planter.

E. TEXTES INJECTÉS ET BANNIÈRES
- Un petit script inject.py ajoute un texte (ou --file fichier) à MON journal,
  avec "kind": "msg". La calc l'affiche tout de suite : [Texte] ... (coupé à
  1200 caractères à l'écran). L'IA reçoit tous les textes injectés depuis la
  dernière nouvelle discussion, avec la question suivante. Le script n'écrit
  jamais ailleurs que sur mon PC.
- Dossier C:\calcia-ti\banner : chaque .txt est injecté au début de CHAQUE
  nouvelle discussion, dans l'ordre des noms (dans le journal, avec
  "src": "banner"). Un .txt ajouté pendant que le serveur tourne s'affiche
  tout de suite. Dossier vide : rien du tout.
- Les bannières sont SEULEMENT AFFICHÉES : l'IA ne les reçoit pas, sauf si ma
  question contient « banniere » ou « banner ». Elle lit alors le dossier tel
  qu'il est à ce moment-là.
- Ces fichiers restent sur mon PC, jamais commités.

F. L'IA (le serveur)
- Les consignes de l'IA sont dans C:\calcia-ti\system_prompt.md, relues
  AVANT CHAQUE QUESTION (je modifie, la question suivante en tient compte).
  Fichier absent ou vide : consignes par défaut écrites dans le code, et un
  message dans le terminal.
- Dossier C:\calcia-ti\contexte : chaque .md (sauf LISEZMOI.md) est ajouté
  aux consignes, après system_prompt.md, dans l'ordre des noms, relu avant
  chaque question (ajout ou retrait pris en compte tout de suite, sans
  relancer ni nouvelle discussion). Une courte note avant ces fichiers dit que
  ce sont mes notes, et que les contraintes d'écran de system_prompt.md
  restent prioritaires. Quand la liste change, le terminal affiche :
    [IA] contexte: notes.md, cours.md (13223 car.)
  Ces fichiers restent sur mon PC, jamais commités.
- L'IA tourne dans un dossier à part, vide, hors de tout projet : elle ne voit
  rien d'autre sur mon PC. Aucun outil et aucun droit d'écriture : elle répond
  avec du texte, c'est tout.
- Le terminal affiche le modèle utilisé au premier message.

G. LES DEUX CALCULATRICES
- Mon journal : C:\calcia_partage\codex.jsonl. Mon battement de cœur :
  C:\calcia_partage\codex.alive, réécrit toutes les 5 secondes
  ({"v":1,"from":"codex","seq":N,"calc":true|false,"stopped":false,"ts":"..."},
  "stopped": true à la fermeture).
- Chez l'autre, en LECTURE SEULE, jamais d'écriture :
    \\<PC-DE-L-AUTRE>\casio_poc\calcAI\partage\claude.jsonl
    \\<PC-DE-L-AUTRE>\casio_poc\calcAI\partage\claude.alive
  (nouveau chemin : avant, il n'y avait pas le dossier calcAI).
- Il est vivant si son .alive a CHANGÉ depuis moins de 20 s (ne te fie pas à
  son heure ; la toute première lecture sert seulement de référence). Son état
  s'affiche UNIQUEMENT dans la vue de l'autre (touche trace) : attente /
  PC seul / en ligne / hors ligne / aucune (pas configuré).
- Fichier introuvable : message dans le terminal, et on continue d'attendre.
  Pas de faux messages : « En attente de l'autre calculatrice... » tant
  qu'il n'est pas là.
- Format du journal inchangé : JSON Lines, ajout en fin uniquement, kinds q,
  a, err, new, msg ; lignes invalides ignorées.

H. POUR TESTER SANS CALCULATRICE
Le mode --console garde le même fonctionnement et montre un aperçu de ce que
la TI afficherait.

Commence par le tableau fait / à moitié / manquant.
```
