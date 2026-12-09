#!/usr/bin/env bash
# Einmalig für die E-Mails über Brevo (Ferdinand 09.12.2026) – in der Google Cloud Shell ausführen.
# Legt das Dienstkonto „mail-versand“ an: darf nur Firestore (srv/brevo + Ratenbremse), Logs schreiben und
# Firebase-Anmeldelinks erzeugen. Das Hochlade-Konto gh-deploy darf es verwenden. Kein Schlüssel, keine Datei.
# Mehrfach ausführen schadet nicht.
set -euo pipefail
PROJ=reiseplan-849ef
gcloud config set project "$PROJ" >/dev/null
SA="mail-versand@$PROJ.iam.gserviceaccount.com"
DEP="gh-deploy@$PROJ.iam.gserviceaccount.com"
gcloud services enable identitytoolkit.googleapis.com --quiet
gcloud iam service-accounts describe "$SA" >/dev/null 2>&1 || gcloud iam service-accounts create mail-versand --display-name="Function mailBestaetigen/mailPasswort (Brevo)" --quiet
for R in roles/datastore.user roles/logging.logWriter roles/firebaseauth.admin roles/serviceusage.serviceUsageConsumer; do
  gcloud projects add-iam-policy-binding "$PROJ" --member="serviceAccount:$SA" --role="$R" --condition=None --quiet >/dev/null && echo "   $SA ← $R"
done
gcloud iam service-accounts add-iam-policy-binding "$SA" --member="serviceAccount:$DEP" --role=roles/iam.serviceAccountUser --quiet >/dev/null && echo "   $DEP darf $SA verwenden"
echo "FERTIG."
