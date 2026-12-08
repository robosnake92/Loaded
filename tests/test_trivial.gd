extends TestCase


func test_arithmetic() -> void:
	check_eq(1 + 1, 2, "addition")


func test_cli_args_parse() -> void:
	var args := CliArgs.parse(PackedStringArray(["--capture", "a.png", "--xray"]))
	check_eq(args.get("capture"), "a.png", "value flag")
	check_eq(args.get("xray"), "true", "bare flag")
