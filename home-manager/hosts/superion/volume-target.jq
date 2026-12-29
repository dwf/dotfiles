# From `pw-dump` output, the node.name of the sink the volume keys should
# adjust, or nothing to use the default sink. Only when the default is
# EasyEffects' virtual sink (whose volume has no effect): the real sink its
# chain (ee_* nodes) feeds, else the highest-priority real sink.
([.[] | select(.type == "PipeWire:Interface:Metadata" and .props["metadata.name"] == "default")
  | .metadata[] | select(.key == "default.audio.sink") | .value.name] | first // "") as $default
| ([.[] | select(.type == "PipeWire:Interface:Node")]
  | map({key: (.id | tostring), value: (.info.props // {})}) | from_entries) as $props
| def real_sink: .["media.class"] == "Audio/Sink"
    and ((.["node.name"] // "") | startswith("easyeffects") | not);
if ($default | startswith("easyeffects") | not) then empty
else
  ( [.[] | select(.type == "PipeWire:Interface:Link") | .info
      | select(($props[.["output-node-id"] | tostring]["node.name"] // "") | startswith("ee_"))
      | $props[.["input-node-id"] | tostring]
      | select(real_sink) | .["node.name"]] | first )
  // ( [$props[] | select(real_sink)]
      | max_by(.["priority.session"] // 0) | .["node.name"]? )
  // empty
end
