package hscript.cache;

import haxe.ds.Either;
import hscript.Config.isBlocked as isBlacklisted;

class VariableCache {

	/** `varLocationCache` **/
    public final routes:Map<String, VariableLocation>;

	/** 
	 * `__typeResolveCache`. Caches Type.resolveClass/resolveEnum results for VNotFound identifiers. 
	 * Classes don't change at runtime, so this is safe to keep. 
	**/
	private final types:Map<String, Either<Class<Dynamic>, Enum<Dynamic>>>;

	/** `__fieldPathCache` **/
    private final paths:Map<Expr, PathInfo>;

	/** `__fieldTypeCache` **/
    private final typePaths:Map<String, Dynamic>;

	private final _functionBodyCache:Map<Expr, Bool>;

    public function new() {
		routes = [];
		types = [];
		paths = [];
		typePaths = [];
		_functionBodyCache = [];
	}

	public inline function cache(id:String, kind:VariableLocation) {
		routes.set(id, kind);
	}

	public inline function getCache(id:String):Null<VariableLocation> {
		return routes.get(id);
	}

	// public inline function hasCache(id:String):Bool {
	// 	return routes.exists(id);
	// }

	public inline function removeCache(id:String):Bool {
		return routes.remove(id);
	}

	public inline function setNotFound(id:String) {
		cache(id, VNotFound);
	}

	public function cacheType(id:String):Dynamic {
		if(isBlacklisted(id)) return null;
		if(hasCacheType(id)) return getType(id);
		final cl = Tools.safeResolveClass(id);
		if(cl != null) {
			types.set(id, Left(cl));
			return cl;
		}
		final en = Tools.safeResolveEnum(id);
		if(en != null) {
			types.set(id, Right(en));
			return en;
		}
		return null;
	}

	private inline function hasCacheType(id:String):Bool {
		return types.exists(id);
	}

	public inline function getType(id:String):Dynamic {
		return switch(types[id]) {
			case Left(cls): cls;
			case Right(en): en;
		}
	}

	public function removeType(id:String):Bool {
		return types.remove(id);
	}

	private function getExprPath(e:Expr):Null<String> {
		switch(Tools.expr(e)) {
			case EIdent(id):
				return id;
			case EField(e2, f, _):
				var parent = getExprPath(e2);
				if(parent != null)
					return parent + "." + f;
				return null;
			default:
				return null;
		}
	}

	public function getFieldPathInfo(e:Expr, f:String, node:Expr):PathInfo {
		#if hscriptPos
		var info:PathInfo = paths.get(node);
		if(info != null) return info;
		final path = getExprPath(e);
		if (path == null) return null;
		info = {path: path, fullPath: path + "." + f};
		paths.set(node, info);
		return info;
		#else
		final path = getExprPath(e);
		if (path == null) return null;
		return {path: path, fullPath: path + "." + f};
		#end
	}

	private static final INVALID_TYPE_PATH:{} = {}; // TODO: maybe use something else

	/** resolveFieldTypeCached **/
	public function resolveFieldPathCache(fullPath:String):Dynamic {
		if(isBlacklisted(fullPath)) return null;

		final v:Dynamic = typePaths.get(fullPath);
		if(v != null) return v == INVALID_TYPE_PATH ? null : v;
		
		var cl:Dynamic = Tools.safeResolveClass(fullPath);
		if (cl == null)
			cl = Tools.safeResolveEnum(fullPath);
		typePaths.set(fullPath, cl != null ? cl : INVALID_TYPE_PATH);
		
		return cl;
	}

	public function exprHasFunctionLiteral(e:Expr):Bool {
		final body = _functionBodyCache.get(e);
		if(body != null) return body;
		var hasFunctionLiteral:Bool = true;
		try {
			hasFunctionLiteral = Tools.walkHasFunctionLiteral(e);
		} catch (err:Dynamic) {
			hasFunctionLiteral = true;
		}
		_functionBodyCache.set(e, hasFunctionLiteral);
		return hasFunctionLiteral;
	}

	public function invalidate() {
		routes.clear();
		types.clear();
		paths.clear();
		typePaths.clear();
		_functionBodyCache.clear();
	}
}

@:structInit
class PathInfo {
    public final path:String;
    public final fullPath:String;
}
