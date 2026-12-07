package hscript.cache;

import haxe.ds.ObjectMap;

import hscript.IHScriptCustomBehaviour;
import hscript.IHScriptCustomAccessBehaviour;
import hscript.Expr.UInt8;

class AccessBehaviourCache {
	private static final __behaviourKindCache:ObjectMap<Dynamic, BehaviourKind> = new ObjectMap<Dynamic, BehaviourKind>();

	public static function behaviourKindOf(o:Dynamic):BehaviourKind {
		final cls:Null<Class<Dynamic>> = Type.getClass(o);
		if (cls == null) {
			if (o is IHScriptCustomAccessBehaviour) return CUSTOM_ACCESS;
			if (o is IHScriptCustomBehaviour) return CUSTOM;
			return NORMAL;
		}
		var kind:Null<BehaviourKind> = __behaviourKindCache.get(cls);
		if (kind != null)
			return kind;
		kind = (o is IHScriptCustomAccessBehaviour) ? CUSTOM_ACCESS : ((o is IHScriptCustomBehaviour) ? CUSTOM : NORMAL);
		__behaviourKindCache.set(cls, kind);
		return kind;
	}
}

enum abstract BehaviourKind(UInt8) {
    var NORMAL = 0;
    var CUSTOM = 1;
    var CUSTOM_ACCESS = 2;
}