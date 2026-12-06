# Desactiver le mode examen au branchement - Graph 35+E II

Tu lances le script quand tu veux ; tant qu'il tourne, chaque calc branchee
en **Cle USB** sort du mode examen toute seule. Tu fermes la fenetre (ou
Ctrl+C) et il n'y a plus rien qui tourne. Pas de demarrage auto, pas de log.

## Lancer

```powershell
powershell -ExecutionPolicy Bypass -File loopstop_exam_mode\lever_mode_examen.ps1
```

1. Branche la calc et choisis **Cle USB** sur la calc (seule etape a la main).
2. Attends que le script affiche "Echange fait".
3. Debranche la calc (ou ejecte-la) : la LED d'examen s'eteint.

Avec `-UneFois`, le script s'arrete apres la premiere calc.

## Ce qu'il fait

La calc quitte le mode examen quand un vrai PC a ecrit sur son lecteur et
qu'on la debranche. A chaque branchement, le script :

1. cree le dossier `_CIATMP1`, puis le supprime
2. **change le nombre** de ses dossiers `_CIA_<date-heure>` sur la calc : il en
   ajoute un la fois d'apres (1 -> 2), en enleve un la fois suivante (2 -> 1),
   et ainsi de suite (au tout debut : 0 -> 1)

Ce qui compte, c'est qu'il y ait un **vrai changement** entre le moment ou on
branche et le moment ou on debranche : la calc compare les deux (teste sur la
vraie calc). Ca ne marche pas si on enleve le dossier a la fin (0 -> 0), ni si
on le remplace par un autre nom (1 -> 1). D'ou l'alternance. Il y a toujours au
moins un dossier, jamais plus de deux, rien ne s'empile.

Le script ne supprime que ses propres dossiers (`_CIATMP1`, `_CIATMP2`,
`_CIA_<12 chiffres>`), et seulement s'ils sont vides : jamais rien d'autre sur
la calc. Si le lecteur n'est pas pret ou si l'echange echoue, il reessaie tout
seul tant que la calc reste branchee.

## Avec CalcIA

Les deux vont ensemble, et peuvent tourner en meme temps. Le serveur CalcIA
n'ouvre que la calc en mode CalcIA ; en mode Cle USB il la repere seulement,
sans l'ouvrir. Le script, lui, ne fait que lire la liste des appareils USB et
n'ecrit que sur le lecteur du mode Cle USB : quand la calc est en mode CalcIA,
il la laisse tranquille. Aucun des deux ne prend la liaison USB a l'autre.
En mode examen la calc bloque les add-ins, donc :

1. branche en Cle USB avec ce script lance, puis debranche -> mode examen
   desactive ;
2. lance CalcIA sur la calc, rebranche -> ca marche.

## Mettre la calc en mode examen (pour tester)

Calc eteinte, appuyer en meme temps sur **COS**, **7** et **AC/ON**, puis
valider avec **F1**. La LED clignote.
