class_name EntFactory
extends RefCounted
static func make(t: String) -> Ent:
	match t:
		"door": return EDoor.new()
		"exit": return EExit.new()
		"button": return EButton.new()
		"pedestal": return EPedestal.new()
		"gate": return EGate.new()
		"checkpoint": return ECheckpoint.new()
		"flip": return EFlip.new()
		"ramp": return ERamp.new()
		"laser": return ELaser.new()
		"catcher": return ECatcher.new()
		"relay": return ERelay.new()
		"bridge": return EBridge.new()
		"funnel": return EFunnel.new()
		"field": return EField.new()
		"gel": return EGel.new()
		"plate": return EPlate.new()
		"launcher": return ELauncher.new()
		"orb_catcher": return EOrbCatcher.new()
		"platform": return EPlatform.new()
		"crusher": return ECrusher.new()
		"obj": return EObj.new()
	return null
