#!/usr/bin/env bash
# Usage: ./snapshot.sh <mac|ios|both> <screen>... renders only the named screens, light + dark, to snapshots/. Run ./build.sh first.
set -euo pipefail
cd "$(dirname "$0")"

ALL=( login login-unreachable sidebar sidebar-flat sidebar-compact sidebar-draft sidebar-search sidebar-hidden sidebar-active sidebar-active-empty sidebar-rooms sidebar-servers servers add-server new-bot-servers search-result other-conversation unreachable connecting avatars avatar-picker avatar-eyes chat chat-history chat-earlier-loading chat-earlier-failed chat-selection chat-timestamps chat-worklog chat-worklog-tools chat-question chat-questions chat-questions-snacks chat-question-long chat-question-expired chat-offline chat-attachments chat-dictation chat-mentions chat-slash chat-slash-output composer-line composer-lines composer-running composer-running-text chat-steer chat-steer-taken chat-waiting chat-busy-elsewhere chat-subagent-working chat-teammate-waits chat-teammate-waits-failed chat-mention-peek chat-mention-chat chat-agent-message chat-agent-message-group chat-delivery-failure chat-limit-failure chat-routine chat-window chat-window-inspector chat-window-missing chat-a2ui chat-a2ui-cards chat-a2ui-form chat-a2ui-table chat-a2ui-table-expanded chat-a2ui-chart chat-a2ui-components chat-a2ui-map chat-a2ui-carousel chat-a2ui-carousel-states chat-a2ui-pinned chat-a2ui-pinned-sheet chat-a2ui-pinned-several chat-a2ui-expanded chat-a2ui-updates chat-a2ui-streaming chat-a2ui-table-streaming chat-a2ui-servings chat-a2ui-servings-scaled chat-a2ui-saved chat-a2ui-timer chat-a2ui-shopping chat-reactions chat-markdown-table chat-markdown-table-wide layout layout-inspector readme inspector-info inspector-poked inspector-grumpy inspector-tasks inspector-routines inspector-routines-empty edit-routine inspector-look inspector-look-portrait inspector-look-generating inspector-voice inspector-rooms profile-skills bot-page chat-options chat-context context-rings notifications settings-account settings-account-signed-out settings-notifications settings-notifications-ask settings-notifications-servers new-bot new-bot-advanced model-for-all-bots model-for-all-bots-running model-for-all-bots-failed model-for-all-bots-one new-group group-chat group-chat-paused group-chat-context group-chat-routine group-chat-reply group-chat-reply-pinned group-chat-files group-welcome group-inspector group-inspector-members chat-payment chat-payment-holding chat-payment-approved chat-payment-loading chat-payment-failed chat-payment-unverified chat-payment-punycode chat-payment-countdown chat-payment-notice chat-payment-offer chat-payment-offer-history chat-payment-receipts chat-approval-folder chat-approval-site chat-approval-unknown chat-approval-send chat-approval-send-long chat-approval-send-cut chat-approval-mcp chat-approval-other chat-approval-rename chat-approval-create chat-approval-update chat-approval-sql chat-approval-command chat-approval-opaque chat-approval-details inspector-shops inspector-shops-empty inspector-shops-no-card inspector-shops-several add-shop add-shop-error inspector-shops-update-error inspector-shops-code-mismatch add-card add-card-invalid replace-card add-card-http add-card-cover inspector-passwords inspector-passwords-empty inspector-passwords-error inspector-passwords-offline inspector-passwords-narrow add-login add-login-invalid edit-login connect-1password inspector-connections add-connection add-connection-app custom-connection github-connection connection-page connection-page-many connection-page-sign-in connection-add-to connection-add-to-result voice-activity chat-voice sidebar-voice widget-pinned-card widget-pinned-card-empty share-sheet share-sheet-too-large )
PLATFORM="${1:-}"
shift || true
SCREENS=( "$@" )
if [[ ! $PLATFORM =~ ^(mac|ios|both)$ || ${#SCREENS[@]} -eq 0 ]]; then
  echo "usage: ./snapshot.sh <mac|ios|both> <screen>...  (screens: ${ALL[*]})" >&2
  exit 1
fi
for screen in "${SCREENS[@]}"; do
  [[ " ${ALL[*]} " == *" $screen "* ]] || { echo "unknown screen: $screen" >&2; exit 1; }
done
FIXTURE_ARGS=( -server hermes.example.com -username gustaf )
[[ " ${SCREENS[*]} " == *" chat-a2ui-saved "* ]] && FIXTURE_ARGS+=( -historyFile "$PWD/Tests/fixtures/chat.a2ui-servings.history.json" )
[[ " ${SCREENS[*]} " == *" chat-reactions "* ]] && FIXTURE_ARGS+=( -historyFile "$PWD/Tests/fixtures/chat.reactions.contract.v0.23.6.json" )
[[ " ${SCREENS[*]} " == *" chat-markdown-table "* ]] && FIXTURE_ARGS+=( -historyFile "$PWD/Tests/fixtures/chat.markdown-table.history.json" )
MAC_APP=.build/Build/Products/Debug/Crew.app/Contents/MacOS/Crew
IOS_APP=.build/Build/Products/Debug-iphonesimulator/Crew.app
mkdir -p snapshots

if [[ $PLATFORM != ios ]]; then
  for screen in "${SCREENS[@]}"; do
    for appearance in Light Dark; do
      suffix=$([[ $appearance == Dark ]] && echo "-dark" || echo "")
      "$MAC_APP" -snapshot "$screen" -AppleInterfaceStyle "$appearance" -ApplePersistenceIgnoreState YES "${FIXTURE_ARGS[@]}" >snapshots/.out 2>/dev/null &
      pid=$!
      ( sleep 20 && kill "$pid" 2>/dev/null ) &
      wait "$pid"
      cp "$(tail -1 snapshots/.out)" "snapshots/macos-${screen}${suffix}.png"
      echo "▸ snapshots/macos-${screen}${suffix}.png"
    done
  done
  rm -f snapshots/.out
fi
[[ $PLATFORM == mac ]] && exit 0

DEVICE=$(xcrun simctl list devices available | awk -v name="${IOS_SIMULATOR:-iPhone 18 Pro}" '/^-- iOS 27/{ios=1; next} /^--/{ios=0} ios && index($0, name " (") {match($0, /[0-9A-F-]{36}/); print substr($0, RSTART, RLENGTH); exit}')
if [[ -z "$DEVICE" ]]; then
  echo "No iOS 27 simulator, skipping iOS snapshots"
  exit 0
fi
WAS_BOOTED=$(xcrun simctl list devices | grep -q "$DEVICE) (Booted" && echo yes || echo no)
xcrun simctl bootstatus "$DEVICE" -b >/dev/null
xcrun simctl status_bar "$DEVICE" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$DEVICE" "$IOS_APP"
for appearance in light dark; do
  xcrun simctl ui "$DEVICE" appearance "$appearance"
  suffix=$([[ $appearance == dark ]] && echo "-dark" || echo "")
  for screen in "${SCREENS[@]}"; do
    xcrun simctl terminate "$DEVICE" dev.gustaf.crew 2>/dev/null || true
    rm -f snapshots/.out
    xcrun simctl launch --stdout="$PWD/snapshots/.out" "$DEVICE" dev.gustaf.crew -snapshot "$screen" "${FIXTURE_ARGS[@]}" >/dev/null
    # A just-created simulator's first launch takes 30 to 100 s to draw.
    deadline=$((SECONDS + 180))
    until grep -q ready snapshots/.out 2>/dev/null; do
      (( SECONDS < deadline )) || { echo "✗ ios-${screen}${suffix}: the app never printed ready, no screenshot taken" >&2; exit 1; }
      sleep 0.5
    done
    xcrun simctl io "$DEVICE" screenshot "snapshots/ios-${screen}${suffix}.png" >/dev/null 2>&1
    echo "▸ snapshots/ios-${screen}${suffix}.png"
  done
done
rm -f snapshots/.out
xcrun simctl ui "$DEVICE" appearance light
xcrun simctl terminate "$DEVICE" dev.gustaf.crew 2>/dev/null || true
if [[ $WAS_BOOTED == no ]]; then xcrun simctl shutdown "$DEVICE"; fi
