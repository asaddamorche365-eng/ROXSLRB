extends Node
# Global constants. Server = the existing Cloudflare Worker (accounts, friends, maps, invites, live sync).

const SERVER := "https://roxslob.asaddamorche365.workers.dev"
const WS_SERVER := "wss://roxslob.asaddamorche365.workers.dev"
const UPDATE_URL := "https://github.com/asaddamorche365-eng/ROXSLRB/releases/download/godot-latest/version.json"

# Low-end phone profile (same idea as the web version: <=3 GB RAM or <=4 cores)
var low_end := false

func _ready() -> void:
	low_end = OS.get_processor_count() <= 4
