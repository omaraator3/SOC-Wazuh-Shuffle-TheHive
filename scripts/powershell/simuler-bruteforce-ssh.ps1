# Laboratoire isole uniquement : brute force SSH contre VM-VICTIM (regles 5710 / 5712)
1..10 | ForEach-Object { ssh -o BatchMode=yes -o StrictHostKeyChecking=no fakeuser@192.168.56.40 }
