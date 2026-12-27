#!/usr/bin/env bash
#
# run-tests.sh : lance les tests unitaires d'un projet en détectant son type
# et rassemble les rapports JUnit XML dans le dossier test-results/.
#
# Projets pris en charge :
#   - Node.js (package.json)        -> npm test
#   - Gradle  (build.gradle[.kts])  -> ./gradlew clean test
#
# Utilisation : ./run-tests.sh [dossier_du_projet]   (par défaut : dossier courant)
#
# Codes de sortie :
#   0  tous les tests passent
#   1  au moins un test échoue
#   2  projet non reconnu ou dépendance manquante
#   3  les tests ont tourné mais aucun rapport JUnit n'a été produit

set -uo pipefail

PROJECT_DIR="${1:-.}"
RESULTS_DIR="test-results"

log()   { echo "[run-tests] $*"; }
fail()  { echo "[run-tests] ERREUR : $1" >&2; exit "${2:-2}"; }

require_cmd() {
    command -v "$1" > /dev/null 2>&1 || fail "la commande '$1' est introuvable. $2"
}

cd "$PROJECT_DIR" 2> /dev/null || fail "dossier '$PROJECT_DIR' introuvable"

# --------------------------------------------------------------------------
# Détection du type de projet
# --------------------------------------------------------------------------
if [[ -f package.json ]]; then
    PROJECT_TYPE="node"
elif [[ -f build.gradle || -f build.gradle.kts ]]; then
    PROJECT_TYPE="gradle"
else
    fail "type de projet non reconnu dans '$(pwd)' (ni package.json, ni build.gradle)"
fi
log "Projet détecté : $PROJECT_TYPE ($(pwd))"

# --------------------------------------------------------------------------
# Nettoyage des résultats précédents
# --------------------------------------------------------------------------
rm -rf "$RESULTS_DIR"
mkdir -p "$RESULTS_DIR"

# --------------------------------------------------------------------------
# Vérification des dépendances et exécution des tests
# --------------------------------------------------------------------------
run_node_tests() {
    require_cmd node "Installez Node.js (v20.19+)."
    require_cmd npm  "Installez npm."
    log "Node $(node --version), npm $(npm --version)"

    if [[ ! -d node_modules ]]; then
        log "node_modules absent : installation des dépendances (npm ci)"
        npm ci || fail "échec de l'installation des dépendances"
    fi

    # Le rapporteur karma-junit écrit dans reports/ (voir karma.conf.js)
    rm -rf reports
    npm test
    TEST_EXIT=$?

    find reports -name '*.xml' -exec cp {} "$RESULTS_DIR"/ \; 2> /dev/null
}

run_gradle_tests() {
    [[ -f gradlew ]] || fail "le wrapper Gradle (gradlew) est introuvable"
    require_cmd java "Installez un JDK 21 ou définissez JAVA_HOME."
    log "$(java -version 2>&1 | head -n 1)"

    # 'clean' supprime aussi les rapports précédents dans build/test-results
    bash ./gradlew clean test --no-daemon
    TEST_EXIT=$?

    find build/test-results/test -name '*.xml' -exec cp {} "$RESULTS_DIR"/ \; 2> /dev/null
}

TEST_EXIT=0
case "$PROJECT_TYPE" in
    node)   run_node_tests ;;
    gradle) run_gradle_tests ;;
esac

# --------------------------------------------------------------------------
# Bilan
# --------------------------------------------------------------------------
REPORT_COUNT=$(find "$RESULTS_DIR" -name '*.xml' | wc -l | tr -d ' ')

if [[ "$REPORT_COUNT" -eq 0 ]]; then
    fail "aucun rapport JUnit XML généré (code de sortie des tests : $TEST_EXIT)" 3
fi
log "$REPORT_COUNT rapport(s) JUnit XML dans $(pwd)/$RESULTS_DIR"

if [[ "$TEST_EXIT" -ne 0 ]]; then
    fail "des tests ont échoué (code de sortie : $TEST_EXIT)" 1
fi
log "Tous les tests sont passés"
exit 0
