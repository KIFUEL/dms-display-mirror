#!/usr/bin/env bash
ACTION="$1"
ARG2="$2"
ARG3="$3"
ARG4="$4"

OUTPUTS_JSON=$(niri msg --json outputs 2>/dev/null)

if [ -z "$OUTPUTS_JSON" ]; then
    echo '{"error": "niri not running"}'
    exit 1
fi

get_internal() {
    echo "$OUTPUTS_JSON" | jq -r 'keys[] | select(startswith("eDP") or startswith("LVDS") or startswith("builtin"))' | head -n 1
}

get_externals() {
    echo "$OUTPUTS_JSON" | jq -r 'keys[] | select((startswith("eDP") or startswith("LVDS") or startswith("builtin")) | not)'
}

case "$ACTION" in
    extend)
        pkill wl-mirror 2>/dev/null
        INT=$(get_internal)
        EXTS=$(get_externals)
        
        if [ -n "$INT" ]; then
            niri msg output "$INT" on >/dev/null 2>&1
            niri msg output "$INT" position set 0 0 >/dev/null 2>&1
            INT_WIDTH=$(echo "$OUTPUTS_JSON" | jq -r ".\"$INT\".logical.width // .\"$INT\".modes[0].width // 1920")
            OFFSET_X=$INT_WIDTH
        else
            OFFSET_X=0
        fi
        
        for EXT in $EXTS; do
            niri msg output "$EXT" on >/dev/null 2>&1
            niri msg output "$EXT" position set $OFFSET_X 0 >/dev/null 2>&1
            EXT_WIDTH=$(echo "$OUTPUTS_JSON" | jq -r ".\"$EXT\".logical.width // .\"$EXT\".modes[0].width // 1920")
            OFFSET_X=$((OFFSET_X + EXT_WIDTH))
        done
        echo '{"status": "success", "mode": "extend"}'
        ;;
    mirror_wl)
        SRC="$ARG2"
        TARGET="$ARG3"
        IS_FULL="$ARG4"
        INT=$(get_internal)
        ALL=$(echo "$OUTPUTS_JSON" | jq -r 'keys[]')
        
        for OUT in $ALL; do
            niri msg output "$OUT" on >/dev/null 2>&1
        done

        if command -v wl-mirror >/dev/null 2>&1; then
            pkill wl-mirror 2>/dev/null
            if [ -z "$SRC" ]; then
                SRC="$INT"
                [ -z "$SRC" ] && SRC=$(echo "$ALL" | head -n 1)
            fi

            if [ "$IS_FULL" = "window" ]; then
                wl-mirror --title "Espejo $SRC" "$SRC" >/dev/null 2>&1 &
            elif [ -n "$TARGET" ]; then
                wl-mirror --fullscreen-output "$TARGET" "$SRC" >/dev/null 2>&1 &
            else
                wl-mirror --fullscreen "$SRC" >/dev/null 2>&1 &
            fi
            PID=$!
            echo "{\"status\": \"success\", \"mode\": \"mirror_wl\", \"pid\": $PID, \"source\": \"$SRC\", \"target\": \"$TARGET\"}"
        else
            echo '{"error": "wl-mirror not installed"}'
        fi
        ;;
    stop_wl)
        pkill wl-mirror 2>/dev/null
        echo '{"status": "success", "mode": "stop_wl"}'
        ;;
    internal)
        pkill wl-mirror 2>/dev/null
        INT=$(get_internal)
        EXTS=$(get_externals)
        if [ -n "$INT" ]; then
            niri msg output "$INT" on >/dev/null 2>&1
            niri msg output "$INT" position set 0 0 >/dev/null 2>&1
        fi
        for EXT in $EXTS; do
            niri msg output "$EXT" off >/dev/null 2>&1
        done
        echo '{"status": "success", "mode": "internal"}'
        ;;
    external)
        pkill wl-mirror 2>/dev/null
        INT=$(get_internal)
        EXTS=$(get_externals)
        if [ -n "$INT" ]; then
            niri msg output "$INT" off >/dev/null 2>&1
        fi
        OFFSET_X=0
        for EXT in $EXTS; do
            niri msg output "$EXT" on >/dev/null 2>&1
            niri msg output "$EXT" position set $OFFSET_X 0 >/dev/null 2>&1
            EXT_WIDTH=$(echo "$OUTPUTS_JSON" | jq -r ".\"$EXT\".logical.width // .\"$EXT\".modes[0].width // 1920")
            OFFSET_X=$((OFFSET_X + EXT_WIDTH))
        done
        echo '{"status": "success", "mode": "external"}'
        ;;
    toggle)
        OUT_NAME="$ARG2"
        IS_OFF=$(echo "$OUTPUTS_JSON" | jq -r ".\"$OUT_NAME\".logical == null")
        if [ "$IS_OFF" = "true" ]; then
            niri msg output "$OUT_NAME" on >/dev/null 2>&1
        else
            niri msg output "$OUT_NAME" off >/dev/null 2>&1
        fi
        echo '{"status": "success", "mode": "toggle"}'
        ;;
    scale)
        OUT_NAME="$ARG2"
        SCALE_VAL="$ARG3"
        niri msg output "$OUT_NAME" scale "$SCALE_VAL" >/dev/null 2>&1
        echo '{"status": "success", "mode": "scale"}'
        ;;
    status)
        echo "$OUTPUTS_JSON"
        ;;
    *)
        echo '{"error": "invalid action"}'
        exit 1
        ;;
esac
