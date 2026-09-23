#!/usr/bin/env bash

set -euo pipefail

CURRENT_DIR="$(pwd -P)"

echo "Working directory: $CURRENT_DIR"

# ------------------------------------------------------------
# Ensure asciidoctor-reducer is available
# ------------------------------------------------------------

if ! command -v asciidoctor-reducer >/dev/null 2>&1; then
    echo "asciidoctor-reducer not found."
    echo "Installing asciidoctor-reducer for the current user..."

    gem install --user-install asciidoctor-reducer

    # Add Ruby's user gem bin directory to PATH.
    GEM_BIN="$(ruby -e 'puts Gem.user_dir')/bin"
    export PATH="$GEM_BIN:$PATH"

    if ! command -v asciidoctor-reducer >/dev/null 2>&1; then
        echo "ERROR: asciidoctor-reducer was installed, but could not be found."
        echo "Expected executable directory:"
        echo "  $GEM_BIN"
        echo
        echo "Try:"
        echo "  export PATH=\"$GEM_BIN:\$PATH\""
        exit 1
    fi
fi

echo "Using asciidoctor-reducer:"
command -v asciidoctor-reducer

echo
echo "Reducing README files..."
echo

# ------------------------------------------------------------
# Insert the GitHub-specific artifactId definition.
#
# macOS uses BSD sed, which requires:
#     sed -i ''
#
# Linux uses GNU sed:
#     sed -i
# ------------------------------------------------------------

insert_artifact_id() {
    local file="$1"
    local artifact_id="$2"

    if [[ "$(uname -s)" == "Darwin" ]]; then
        # macOS / BSD sed
        sed -i '' "1i\\
ifdef::env-github[]\\
:artifactId: ${artifact_id}\\
endif::[]\\
" "$file"
    else
        # Linux / GNU sed
        sed -i "1iifdef::env-github[]\n:artifactId: ${artifact_id}\nendif::[]\n" "$file"
    fi
}

# ------------------------------------------------------------
# Process README-source.adoc files in immediate subdirectories
# ------------------------------------------------------------

while IFS= read -r -d '' subdir; do

    if [[ -f "$subdir/README-source.adoc" ]]; then

        artifact_id="$(basename "$subdir")"

        echo "Processing $subdir/README-source.adoc"

        (
            cd "$subdir"

            asciidoctor-reducer \
                --preserve-conditionals \
                -o README.adoc \
                README-source.adoc

            insert_artifact_id README.adoc "$artifact_id"
        )

    fi

done < <(
    find "$CURRENT_DIR" \
        -mindepth 1 \
        -maxdepth 1 \
        -type d \
        ! -name '.*' \
        -print0
)

# ------------------------------------------------------------
# Process the root README
# ------------------------------------------------------------

if [[ -f "$CURRENT_DIR/README-source.adoc" ]]; then

    echo
    echo "Processing root README-source.adoc"

    asciidoctor-reducer \
        --preserve-conditionals \
        -o "$CURRENT_DIR/README.adoc" \
        "$CURRENT_DIR/README-source.adoc"

fi

# ------------------------------------------------------------
# Show generated/modified files
# ------------------------------------------------------------

echo
echo "README reduction complete."
echo
echo "Git status:"
echo

git status --short -- '*.adoc'
