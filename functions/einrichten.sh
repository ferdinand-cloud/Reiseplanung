#!/usr/bin/env bash
# Einmalige Einrichtung für Push + Notbremse – in der Google Cloud Shell ausführen (console.cloud.google.com → Symbol „>_“ oben rechts).
# Legt KEINE Schlüsseldatei an: GitHub meldet sich ohne Passwort über „Workload Identity Federation“ an,
# und nur Läufe aus GENAU diesem Repository, Zweig main, Datei firebase-functions.yml, nach Freigabe in der Umgebung „produktion“.
# Mehrfach ausführen schadet nicht.
set -euo pipefail
PROJ=reiseplan-849ef
REPO=ferdinand-cloud/Reiseplanung
gcloud config set project "$PROJ" >/dev/null
NUM=$(gcloud projects describe "$PROJ" --format='value(projectNumber)')
echo "Projekt $PROJ ($NUM)"

echo "1/6 Dienste einschalten"
gcloud services enable cloudfunctions.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com run.googleapis.com \
  eventarc.googleapis.com pubsub.googleapis.com cloudscheduler.googleapis.com cloudbilling.googleapis.com iamcredentials.googleapis.com sts.googleapis.com --quiet

echo "2/6 Dienstkonten (je Aufgabe eines, nur nötige Rechte)"
mk(){ gcloud iam service-accounts describe "$1@$PROJ.iam.gserviceaccount.com" >/dev/null 2>&1 || gcloud iam service-accounts create "$1" --display-name="$2" --quiet; }
mk gh-deploy  "GitHub: Functions hochladen"
mk push-chat  "Function pushChat (Firestore)"
mk notbremse  "Function notbremse (Abrechnung trennen)"
DEP="gh-deploy@$PROJ.iam.gserviceaccount.com"
role(){ gcloud projects add-iam-policy-binding "$PROJ" --member="serviceAccount:$1" --role="$2" --condition=None --quiet >/dev/null; echo "   $1 ← $2"; }

echo "3/6 Rechte"
role "push-chat@$PROJ.iam.gserviceaccount.com" roles/datastore.user
role "push-chat@$PROJ.iam.gserviceaccount.com" roles/logging.logWriter
role "push-chat@$PROJ.iam.gserviceaccount.com" roles/eventarc.eventReceiver
role "notbremse@$PROJ.iam.gserviceaccount.com" roles/billing.projectManager
role "notbremse@$PROJ.iam.gserviceaccount.com" roles/datastore.user
role "notbremse@$PROJ.iam.gserviceaccount.com" roles/logging.logWriter
role "notbremse@$PROJ.iam.gserviceaccount.com" roles/eventarc.eventReceiver
for R in roles/cloudfunctions.admin roles/run.admin roles/artifactregistry.admin roles/cloudbuild.builds.editor roles/eventarc.admin \
         roles/pubsub.editor roles/cloudscheduler.admin roles/serviceusage.serviceUsageConsumer roles/datastore.user roles/firebase.viewer; do role "$DEP" "$R"; done
# Hochladen darf die Functions nur unter diesen Konten starten (nicht unter beliebigen)
for SA in push-chat notbremse "$NUM-compute" appspot; do
  E="$SA@$PROJ.iam.gserviceaccount.com"; [ "$SA" = "$NUM-compute" ] && E="$NUM-compute@developer.gserviceaccount.com"; [ "$SA" = appspot ] && E="$PROJ@appspot.gserviceaccount.com"
  if gcloud iam service-accounts describe "$E" >/dev/null 2>&1; then
    gcloud iam service-accounts add-iam-policy-binding "$E" --member="serviceAccount:$DEP" --role=roles/iam.serviceAccountUser --quiet >/dev/null && echo "   $DEP darf $E verwenden"
  else echo "   ($E gibt es noch nicht – wird später nicht gebraucht oder beim ersten Hochladen angelegt)"; fi
done

echo "4/6 Rechte der Google-Dienste für Ereignisse (sonst müsste das Hochladen Projekt-Rechte ändern dürfen)"
# Das Pub/Sub-Dienstkonto von Google entsteht oft erst bei Bedarf – hier ausdrücklich anlegen
gcloud beta services identity create --service=pubsub.googleapis.com --project="$PROJ" --quiet >/dev/null 2>&1 || true
gcloud beta services identity create --service=eventarc.googleapis.com --project="$PROJ" --quiet >/dev/null 2>&1 || true
sleep 5
role "service-$NUM@gcp-sa-pubsub.iam.gserviceaccount.com" roles/iam.serviceAccountTokenCreator || echo "   (Pub/Sub-Dienstkonto noch nicht da – erledigt das Hochladen später selbst)"
# firebase deploy prüft diese Rechte und will sie sonst selbst setzen (dürfte es nicht): hier vorab vergeben
role "$NUM-compute@developer.gserviceaccount.com" roles/run.invoker || true
role "$NUM-compute@developer.gserviceaccount.com" roles/eventarc.eventReceiver || true
role "service-$NUM@gcp-sa-eventarc.iam.gserviceaccount.com" roles/eventarc.serviceAgent || true
role "push-chat@$PROJ.iam.gserviceaccount.com" roles/serviceusage.serviceUsageConsumer
role "notbremse@$PROJ.iam.gserviceaccount.com" roles/serviceusage.serviceUsageConsumer
# Hochlade-Konto darf die Projekt-Rechte nur LESEN (zum Prüfen), nicht ändern
role "$DEP" roles/iam.securityReviewer

echo "5/6 Anmeldung ohne Schlüssel für GitHub (nur $REPO, nur main)"
gcloud iam workload-identity-pools describe github --location=global >/dev/null 2>&1 || \
  gcloud iam workload-identity-pools create github --location=global --display-name="GitHub" --quiet
gcloud iam workload-identity-pools providers describe reiseplanung --location=global --workload-identity-pool=github >/dev/null 2>&1 || \
  gcloud iam workload-identity-pools providers create-oidc reiseplanung --location=global --workload-identity-pool=github \
    --display-name="Reiseplanung main" --issuer-uri="https://token.actions.githubusercontent.com" \
    --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.ref=assertion.ref,attribute.environment=assertion.environment" \
    --attribute-condition="assertion.repository=='$REPO' && assertion.ref=='refs/heads/main' && assertion.environment=='produktion' && assertion.workflow_ref.startsWith('$REPO/.github/workflows/firebase-functions.yml@')" --quiet
POOL="projects/$NUM/locations/global/workloadIdentityPools/github"
gcloud iam service-accounts add-iam-policy-binding "$DEP" --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/$POOL/attribute.repository/$REPO" --quiet >/dev/null

echo "6/6 Pub/Sub-Thema für die Notbremse"
gcloud pubsub topics describe budget-notbremse >/dev/null 2>&1 || gcloud pubsub topics create budget-notbremse --quiet

echo
echo "FERTIG. Diese zwei Zeilen sind keine Geheimnisse – bitte an Claude schicken:"
echo "WIF_PROVIDER=$POOL/providers/reiseplanung"
echo "WIF_SA=$DEP"

# Nach dem ersten Hochladen (die Dienste gibt es erst dann): Die Auslöser (Eventarc/Pub/Sub) rufen die Funktion mit
# ihrem eigenen Dienstkonto auf – ohne run.invoker antwortet Cloud Run mit 403 und die Funktion läuft nie
# (Fehler 08.12.2026: keine Push-Mitteilung kam an). Nur je Funktion, nicht fürs ganze Projekt.
for f in pushchat:push-chat notbremse:notbremse beobachterabend:push-chat antwortpush:push-chat antwortpushpriv:push-chat markiertpush:push-chat freundpush:push-chat reisepush:push-chat beobanfragepush:push-chat ankuendigungpush:push-chat tipppush:push-chat; do
  gcloud run services add-iam-policy-binding "${f%%:*}" --region=europe-west1 --project="$PROJ" \
    --member="serviceAccount:${f##*:}@$PROJ.iam.gserviceaccount.com" --role=roles/run.invoker >/dev/null 2>&1 \
    && echo "run.invoker für ${f%%:*} gesetzt" || echo "(${f%%:*} noch nicht hochgeladen – nach dem ersten Hochladen erneut ausführen)"
done
