package hscript.cache;

import hscript.Expr.UInt8;

enum abstract VariableLocation(UInt8) {
	var VLocal = 0x00;
	var VPublic;
	var VStatic;
	var VScriptObject;
	var VScriptObjectGetter;
	var VCustomClass;
	var VCustomClassBypass;
	var VClassStatic;
	var VBehaviourClass;
	var VAccessBehaviour;
	var VAccessBehaviourBypass;
	var VNotFound = 0xFF;
}