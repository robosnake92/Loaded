class_name CliArgs extends RefCounted


static func parse(args: PackedStringArray = OS.get_cmdline_user_args()) -> Dictionary:
	var out: Dictionary = {}
	var i := 0
	while i < args.size():
		var arg := args[i]
		if arg.begins_with("--"):
			var key := arg.substr(2)
			if i + 1 < args.size() and not args[i + 1].begins_with("--"):
				out[key] = args[i + 1]
				i += 1
			else:
				out[key] = "true"
		i += 1
	return out


static func has_flag(key: String, args: PackedStringArray = OS.get_cmdline_user_args()) -> bool:
	return parse(args).has(key)


static func value(key: String, default: String, args: PackedStringArray = OS.get_cmdline_user_args()) -> String:
	return str(parse(args).get(key, default))
