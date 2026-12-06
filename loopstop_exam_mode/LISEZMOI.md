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

1. cree le dossier `_CIATMP1`
2. le supprime
3. cree le dossier `_CIATMP2` et le **laisse** sur la calc

Il faut que `_CIATMP2` reste : si on l'enleve avant de debrancher, la calc ne
voit plus de changement et garde le mode examen (teste sur la vraie calc).
C'est un dossier vide, remplace a chaque branchement, jamais empile. Le script
ne touche a rien d'autre que ces deux dossiers.

## Avec CalcIA

Les deux vont ensemble. Le script ne touche qu'au mode Cle USB : quand la calc
est branchee en mode CalcIA, il la laisse tranquille, et il ne prend pas la
liaison USB au serveur CalcIA. En mode examen la calc bloque les add-ins, donc :

1. branche en Cle USB avec ce script lance, puis debranche -> mode examen
   desactive ;
2. lance CalcIA sur la calc, rebranche -> ca marche.

## Mettre la calc en mode examen (pour tester)

Calc eteinte, appuyer en meme temps sur **COS**, **7** et **AC/ON**, puis
valider avec **F1**. La LED clignote.
