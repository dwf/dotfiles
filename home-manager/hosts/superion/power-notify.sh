# Notifies when mains power is connected or disconnected, and when the
# battery runs low while discharging, with the estimated time remaining.
#
# Polls sysfs rather than waiting on udev: battery capacity changes don't
# reliably produce uevents. POWER_SUPPLY_DIR and POLL_INTERVAL override the
# defaults, for testing.

dir=${POWER_SUPPLY_DIR:-/sys/class/power_supply}
interval=${POLL_INTERVAL:-5}
# Percentages to warn at while discharging, highest first.
levels=(15 5)

read_attr() {
  local value
  read -r value 2>/dev/null <"$1" && printf '%s\n' "$value"
}

on_mains() {
  local supply
  for supply in "$dir"/*; do
    [ "$(read_attr "$supply/type")" = Mains ] &&
      [ "$(read_attr "$supply/online")" = 1 ] && return 0
  done
  return 1
}

battery() {
  local supply
  for supply in "$dir"/*; do
    [ "$(read_attr "$supply/type")" = Battery ] && {
      printf '%s\n' "$supply"
      return 0
    }
  done
  return 1
}

# Time until empty, from the remaining energy (or charge) and the current
# draw; nothing if the draw isn't known yet.
time_left() {
  local bat=$1 remaining rate minutes
  if [ -r "$bat/energy_now" ] && [ -r "$bat/power_now" ]; then
    remaining=$(read_attr "$bat/energy_now") || true
    rate=$(read_attr "$bat/power_now") || true
  else
    remaining=$(read_attr "$bat/charge_now") || true
    rate=$(read_attr "$bat/current_now") || true
  fi
  rate=${rate#-}
  [ -n "$remaining" ] && [ -n "$rate" ] && [ "$rate" -gt 0 ] || return 0
  minutes=$((remaining * 60 / rate))
  if [ "$minutes" -ge 60 ]; then
    printf '%dh %02dm' $((minutes / 60)) $((minutes % 60))
  else
    printf '%dm' "$minutes"
  fi
}

status() {
  local bat=$1 left
  left=$(time_left "$bat")
  printf '%s%%%s' "$(read_attr "$bat/capacity")" "${left:+, about $left left}"
}

# Each notification replaces the last, so they don't pile up.
id=
notify() {
  id=$(notify-send --app-name=Power --print-id ${id:+--replace-id="$id"} "$@")
}

last_mains=
warned=101
while :; do
  if on_mains; then mains=1; else mains=0; fi
  bat=$(battery) || bat=

  if [ -n "$last_mains" ] && [ "$mains" != "$last_mains" ] && [ -n "$bat" ]; then
    if [ "$mains" = 1 ]; then
      notify --expire-time=5000 "󰚥  Plugged in" "$(read_attr "$bat/capacity")%"
      warned=101
    else
      # Let the discharge rate settle before estimating from it.
      sleep 5
      notify --expire-time=10000 "󰚦  Unplugged" "$(status "$bat")"
    fi
  fi

  if [ "$mains" = 0 ] && [ -n "$bat" ]; then
    capacity=$(read_attr "$bat/capacity") || capacity=
    # The lowest level reached and not yet warned about, if any: one
    # warning even when several levels are crossed at once.
    reached=
    for level in "${levels[@]}"; do
      if [ -n "$capacity" ] && [ "$capacity" -le "$level" ] &&
        [ "$warned" -gt "$level" ]; then
        reached=$level
      fi
    done
    if [ -n "$reached" ]; then
      notify --urgency=critical "󰂃  Battery low" "$(status "$bat")"
      warned=$reached
    fi
  fi

  last_mains=$mains
  sleep "$interval"
done
