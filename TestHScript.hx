import haxe.ds.EnumValueMap;
import haxe.ds.Option;
import hscript.Macro;
import hscript.Tools;
import hscript.Async;
import hscript.Printer;
import hscript.Checker;
import haxe.unit.*;
import haxe.Json;

// TODO: tests regex
class TestHScript extends TestCase {
	/**
	 * @param x Code to run
	 * @param v Expected return value
	 * @param vars Variables to use
	 * @param allowTypes Allow types parsing on script (default: false)
	 * @param pos `trace()` call information
	 */
	function assertScript(x:String, v:Dynamic, ?vars:Dynamic, allowTypes = false, allowRegex = false, ?excluded:Array<String>, ?pos:haxe.PosInfos) {
		var p = new hscript.Parser();
		p.allowTypes = allowTypes;
		p.allowRegex = allowRegex;
		p.allowMetadata = true;
		var program = p.parseString(x);
		var bytes = hscript.Bytes.encode(program, allowTypes);
		program = hscript.Bytes.decode(bytes, allowTypes);
		var interp = new hscript.Interp();
		interp.warnHandler = disableWarn; // don't print any warning
		// #if js
		// if( optimize ) interp = new hscript.JsInterp();
		// #end
		if( vars != null )
			for( v in Reflect.fields(vars) )
				interp.variables.set(v,Reflect.field(vars,v));
		if( excluded != null )
			interp.localImportBlacklist = excluded;
		var ret : Dynamic = interp.execute(program);
		interp.dispose();
		if(Reflect.isEnumValue(v) && Reflect.isEnumValue(ret)) {
			if(!Type.enumEq(v, ret)) {
				assertEquals(Std.string(v), Std.string(ret), pos);
			} else {
				assertTrue(true, pos);
			}
		} else assertEquals(v, ret, pos);
	}

	/**
	 * @param code Code to run
	 * @param vars Variables to use
	 * @param allowTypes Allow types parsing on script (default: true)
	 * @param pos `trace()` call information
	 */
	function assertScriptRun(code:String, ?vars:Dynamic, allowTypes:Bool = true, allowRegex = false, ?excluded:Array<String> , ?pos:haxe.PosInfos) {
		var p = new hscript.Parser();
		p.allowTypes = allowTypes;
		p.allowMetadata = true;
		var program = p.parseString(code);
		var bytes = hscript.Bytes.encode(program, allowTypes);
		program = hscript.Bytes.decode(bytes, allowTypes);
		var interp = new hscript.Interp();
		interp.warnHandler = disableWarn; // don't print any warning
		// #if js
		// if( optimize ) interp = new hscript.JsInterp();
		// #end
		if (vars != null)
			for (v in Reflect.fields(vars))
				interp.variables.set(v, Reflect.field(vars, v));
		if (excluded != null)
			interp.localImportBlacklist = excluded;
		var success:Bool = false;
		try {
			interp.execute(program);
			success = true;
		}
		catch(e:hscript.Expr.Error) {
			trace('Error: ${Printer.errorToString(e)}');
		}
		interp.dispose();
		assertTrue(success, pos);
	}

	@:noCompletion static function disableWarn(_:hscript.Expr.Error):Void {}

	function test():Void {
		assertScript("0",0);
		assertScript("var o = { x : 1 }; o.x = 5; o.x", 5);
		assertScript("var o = { x : 1 }; o.x += 2; o.x *= 3; o.x", 9);
		assertScript("var a = 0; var b = 0; if( a == 0 ) a = 1 else b = 2; a + b", 1);
		assertScript("var a = 3; if( a > 2 ) return 5; 3", 5);
		assertScript("for( i in 0...10 ) if( i == 4 ) return i; -1", 4);
		assertScript("var o = { a : 2, b : 3 }; o.a + o.b", 5);
		assertScript("var o = { n : 1 }; var a = o.n++; o.n-- + a + o.n", 4);
		assertScript("0xFF", 255);
		#if !(php || python)
			#if haxe3
			assertScript("0xBFFFFFFF", 0xBFFFFFFF);
			assertScript("0x7FFFFFFF", 0x7FFFFFFF);
			#elseif !neko
			assertScript("n(0xBFFFFFFF)", 0xBFFFFFFF, { n : haxe.Int32.toNativeInt });
			assertScript("n(0x7FFFFFFF)", 0x7FFFFFFF, { n : haxe.Int32.toNativeInt } );
			#end
		#end
		assertScript("-123",-123);
		assertScript("- 123",-123);
		assertScript("1.546",1.546);
		assertScript(".545",.545);
		assertScript("1e5",100000);
		assertScript("1.2e2",120);
		assertScript("100e-2",1);
		assertScript("1.2e-1",0.12);
		assertScript("'bla'","bla");
		assertScript("null",null);
		assertScript("true",true);
		assertScript("false",false);
		assertScript("1 == 2",false);
		assertScript("1.3 == 1.3",true);
		assertScript("5 > 3",true);
		assertScript("0 < 0",false);
		assertScript("-1 <= -1",true);
		assertScript("1 + 2",3);
		assertScript("~545",-546);
		assertScript("'abc' + 55","abc55");
		assertScript("'abc' + 'de'","abcde");
		assertScript("-1 + 2",1);
		assertScript("1 / 5",0.2);
		assertScript("3 * 2 + 5",11);
		assertScript("3 * (2 + 5)",21);
		assertScript("3 * 2 // + 5 \n + 6",12);
		assertScript("3 /* 2\n */ + 5",8);
		assertScript("[55,66,77][1]",66);
		assertScript("[11,22,33,][2]", 33);
		assertScript("var a = [55]; a[0] *= 2; a[0]",110);
		assertScript("x",55,{ x : 55 });
		assertScript("var y = 33; y",33);
		assertScript("{ 1; 2; 3; }",3);
		//assertScript("{ var x = 0; } x",55,{ x : 55 }); // this fails because of how locals are handled
		assertScript("o.val",55,{ o : { val : 55 } });
		assertScript("o.val",null,{ o : {} });
		assertScript("var a = 1; a++",1);
		assertScript("var a = 1; a++; a",2);
		assertScript("var a = 1; ++a",2);
		assertScript("var a = 1; a *= 3",3);
		assertScript("a = b = 3; a + b",6);
		assertScript("add(1,2)",3,{ add : function(x,y) return x + y });
		assertScript("a.push(5); a.pop() + a.pop()",8,{ a : [3] });
		assertScript("if( true ) 1 else 2",1);
		assertScript("if( false ) 1 else 2",2);
		assertScript("var t = 0; for( x in [1,2,3] ) t += x; t",6);
		assertScript("var a = new Array(); for( x in 0...5 ) a[x] = x; a.join('-')","0-1-2-3-4");
		assertScript("(function(a,b) return a + b)(4,5)",9);
		//assertScript("var y = 0; var add = function(a) y += a; add(5); add(3); y", 8);
		assertScript("var a = [1,[2,[3,[4,null]]]]; var t = 0; while( a != null ) { t += a[0]; a = a[1]; }; t",10);
		assertScript("var a = false; do { a = true; } while (!a); a;",true);
		assertScript("var t = 0; for( x in 1...10 ) t += x; t", 45);
		assertScript("var t = 0; for( x in new IntIterator(1,10) ) t +=x; t", 45);
		assertScript("var x = 1; try { var x = 66; throw 789; } catch( e : Dynamic ) e + x",790);
		assertScript("var x = 1; try { var x = 66; throw 789; } catch( e ) e + x",790); // without explicit type
		assertScript("var x = 1; var f = function(x) throw x; try f(55) catch( e : Dynamic ) e + x",56);
		assertScript("var i=2; if( true ) --i; i",1);
		assertScript("var i=0; if( i++ > 0 ) i=3; i",1);
		assertScript("var a = 5/2; a",2.5);
		assertScript("{ x = 3; x; }", 3);
		assertScript("{ x : 3, y : {} }.x", 3);
		assertScript("function bug() return { \n }\nbug().x", null);
		assertScript("1 + 2 == 3", true);
		assertScript("-2 == 3 - 5", true);
		assertScript("var x=-3; x", -3);
		assertScript("var a:Array<Dynamic>=[1,2,4]; a[2]", 4, null, true);
		assertScript("/**/0", 0);
		assertScript("x=1;x*=-2", -2);
		assertScript("var f = x -> x + 1; f(3)", 4);
		assertScript("var f = () -> 55; f()", 55);
		assertScript("var f = (x) -> x + 1; f(3)", 4);
		assertScript("var f = (x:Int) -> x + 1; f(3)", 4);
		assertScript("var f = (x,y) -> x + y; f(3,1)", 4);
		assertScript("var f = (x,y:Int) -> x + y; f(3,1)", 4);
		assertScript("var f = (x:Int,y:Int) -> x + y; f(3,1)", 4);
		assertScript("var f:Int->Int->Int = (x:Int,y:Int) -> x + y; f(3,1)", 4, null, true);
		assertScript("var f:(x:Int, y:Int)->Int = (x:Int,y:Int) -> x + y; f(3,1)", 4, null, true);
		// skipping those until issues with locals are addressed
		//assertScript("var f:(x:Int)->(y:Int, z:Int)->Int = (x:Int) -> (y:Int, z:Int) -> x + y + z; f(3)(1, 2)", 6, null, true);
		//assertScript("var f:(x:Int)->(Int, Int)->Int = (x:Int) -> (y:Int, z:Int) -> x + y + z; f(3)(1, 2)", 6, null, true);
		assertScript("var a = 10; var b = 5; a - -b", 15);
		assertScript("var a = 10; var b = 5; a - b / 2", 7.5);
		assertScript("var a; a", null);
		assertScript("var a = 1, b = 5; a + b;", 6);
		assertScript("var a, b = 5; if (a == null) a = 2; a + b;", 7);
		assertScript("var a:Int; a", null, null, true);
		assertScript("var a:Int = 1, b:Int = 5; a + b;", 6, null, true);
		assertScript("var a:Int, b:Int = 5; if (a == null) a = 2; a + b;", 7, null, true);
		assertScript("false && xxx", false);
		assertScript("true || xxx", true);
		assertScript("[for( x in arr ) switch( x ) { case 1: 55; case 3: 66; default: 0; }].join(':')",'55:0:66',{ arr : [1,2,3] });
		assertScript("switch( x ) { case 1: 55; case 3: 66; default: 0; }",66 ,{ x : 3 });
		assertScript("var a = 1; switch( b ) { default: a = 2; }; a", 2, { b : 2 });
		assertScript("var a = 1; switch( b ) { case 2: a = 100; default: a = 2; }; a", 100, { b : 2 });
		assertScript("var a = 3; switch( b ) { case 2: if (a == 1) { a = 100; } else { a = 99; }; default: a = 2; }; a", 99, { b : 2 });
		assertScript("var f = (x) -> 0x00; f(f = (x) -> 0x01)", 0x00);
		assertScript("var counter = 0; function meow() { counter++; } meow(); counter", 1);
	}

	function testNullFieldAccess():Void {
		var pt = {
			x : 10,
			call : function() { return 11; }
		};
		var vars = {
			ptnull : null,
			pt: pt,
			pt2null : {pt : null},
			pt2: {pt : pt}
		}
		assertScript("ptnull?.x", null, vars);
		//assertScript("ptnull?.pt.x", null, vars); // TODO: fix this later
		assertScript("ptnull?.call()", null, vars);
		//assertScript("ptnull?.pt.call()", null, vars);
		assertScript("pt?.x", 10, vars);
		assertScript("pt?.call()", 11, vars);
		assertScript("pt2null?.pt", null, vars);
		assertScript("pt2null?.pt?.x", null, vars);
		assertScript("pt2null?.pt?.call()", null, vars);
		assertScript("pt2?.pt", pt, vars);
		assertScript("pt2?.pt?.x", 10, vars);
		assertScript("pt2?.pt?.call()", 11, vars);
		assertScript("ptnull ?? 12", 12, vars);
		assertScript("pt2null.pt ?? 12", 12, vars);
		assertScript("ptnull?.x ?? 12", 12, vars);
		assertScript("pt?.x ?? 12", 10, vars);
		assertScript("pt.y ?? 12", 12, vars);
		// we forgot about trigraphs guys ("??=" becomes "#")

		// It only happens on linux systems (not sure if happens on macOS as well). 
		// Fortunately it doesn't affect runtime texts (via `sys.io.File.getContent()`) and 
		// concatenated strings (workaround made for parsing the operator correctly)

		// thanks for looking in the code cne fans!! :3 - Jamextreme140
		#if (linux || mac)
		assertScript("var i = 10; var counter = 0; function meow() { counter += 1; return 10; } i ??" + "= meow(); counter", 0);
		#else
		assertScript("var i = 10; var counter = 0; function meow() { counter += 1; return 10; } i ??= meow(); counter", 0);
		#end
	}

	function testIsOperator():Void {
		assertScript("10 is Int", true);
		assertScript("10.0 is Int", true);
		assertScript("10.1 is Int", false);
		assertScript("10 is Float", true);
		assertScript("10.0 is Float", true);
		assertScript("10.1 is Float", true);
		assertScript("10 is String", false);
		assertScript('"hscript" is String', true);
		assertScript('"" is String', true);
		assertScript('true is Bool', true);
		assertScript('false is Bool', true);
		assertScript('0 is Bool', false);
		assertScript('1 is Bool', false);
		assertScript('1 is Bool', false);
		assertScript("10 is Dynamic", true);
		assertScript("10.1 is Dynamic", true);
		assertScript('"hscript" is Dynamic', true);
		assertScript('null is Int', false);
		assertScript('null is Float', false);
		assertScript('null is String', false);
		assertScript('null is Bool', false);
		assertScript('null is Dynamic', false);
	}

	function testMap():Void {
		var objKey = { ok:true };
		var vars = {
			stringMap: ["foo" => "Foo", "bar" => "Bar"],
			intMap:[100 => "one hundred"],
			objKey: objKey,
			objMap:[objKey => "ok"],
			enumKey:Option.Some("some"),
			enumMap:new EnumValueMap<Option<String>, String>(),
			stringIntMap: ["foo" => 100]
		}
		vars.enumMap.set(vars.enumKey, "ok");

		assertScript('stringMap["foo"]', "Foo", vars);
		assertScript('intMap[100]', "one hundred", vars);
		assertScript('objMap[objKey]', "ok", vars);
		assertScript('enumMap[enumKey]', "ok", vars);
		assertScript('stringMap["a"] = "A"; stringMap["a"]', "A", vars);
		assertScript('intMap[200] = objMap[{foo:false}] = enumMap[enumKey] = "A"', "A", vars);
		assertEquals('A', vars.intMap[200]);
		assertEquals('A', vars.enumMap.get(vars.enumKey));
		for (key in vars.objMap.keys()) {
			if (key != objKey) {
				assertEquals(false, (key:Dynamic).foo);
				assertEquals('A', vars.objMap[key]);
			}
		}
		assertScript('
			var keys = [];
			for (key in stringMap.keys()) keys.push(key);
			keys.join("_");
		', {
			var keys = [];
			for (key in vars.stringMap.keys()) keys.push(key);
			keys.join("_");
		}, vars);
		assertScript('stringMap.remove("foo"); stringMap.exists("foo");', false, vars);
		assertScript('stringMap["foo"] = "a"; stringMap["foo"] += "b"', 'ab', vars);
		assertEquals('ab', vars.stringMap['foo']);
		assertScript('stringIntMap["foo"]++', 100, vars);
		assertEquals(101, vars.stringIntMap['foo']);
		assertScript('++stringIntMap["foo"]', 102, vars);
		assertScript('var newMap = ["foo"=>"foo"]; newMap["foo"];', 'foo', vars);
		#if (!php || (haxe_ver >= 3.3))
		assertScript('var newMap = [enumKey=>"foo"]; newMap[enumKey];', 'foo', vars);
		#end
		assertScript('var newMap = [{a:"a"}=>"foo", objKey=>"bar"]; newMap[objKey];', 'bar', vars);
	}

	function testPackage():Void {
		assertScriptRun('package;');
		assertScriptRun('package my.pack;');
		assertScriptRun('package my.other.pack;');
	}

	function testImport() {
		assertScript('import haxe.ds.StringMap; StringMap', haxe.ds.StringMap);
		assertScript('import Math as HaxeMath; HaxeMath', Math);
		assertScript('using StringTools; "  hscript  ".trim()', "hscript");
		assertScript('using Lambda; [1, 2, 3, 4].find((i) -> return i == 2)', 2);
		// compiled class field imports
		assertScript('import StringTools.contains; contains("hscript", "hscript")', true);
		// scripted class field import
		assertScript('class M {public static function double(val:Float){return val * 2;}} import M.double; double(10)', 20, null, true);
		#if !hscriptNoWildcardImports
		// wildcard imports
		assertScript("import haxe.ds.*; StringMap", haxe.ds.StringMap);
		final script = "import haxe.ds.*; var a = new StringMap(); a.set('hiii', 0xF0); a.get('hiii')";
		assertScript(script, 0xF0);
		assertScript(script+"; StringTools.trim(' hello ')","hello");
		assertScript("import haxe.ds.*; Option.Some(123)", haxe.ds.Option.Some(123));
		#end
	}

	function testClass() {
		final classes = {"TestClass": TestClass};
		assertScript("class M {public var a:Int; function new(a:Int){this.a = a;}} var m = new M(10); m.a", 10, null, true);
		assertScript("class M {public static var N:Int = 10; public static function S(n:Int){return N += n;}} M.S(10)", 20, null, true);
		assertScript("class M {public var a:Int; function new(a:Int){this.a = a;}} class MA extends M {function new() {super(20);}} var ma = new MA(); ma.a", 20, null, true);
		assertScript("class M extends TestClass {function new() {super(16, 16);} override function getSum() {return super.getSum() * 2;}} var m = new M(); m.getSum()", 64, classes, true);
		assertScript("class T extends TestClass {function new() {super(32, 32);} override function getSum() {return getCustomSum(() -> {return 64;});} } var t = new T(); t.getSum()", 64, classes, true);
	}

	function testProperty() {
		assertScript("var hello(default, null):String = 'Hello world!'; hello", "Hello world!", null, true);
		assertScript("var n(default, set):Int = 16; function set_n(v):Int {return n = v;} n += 16; n", 32, null, true);
		assertScript("var p(get, set):Int; var _p:Int = 16; function get_p():Int {return _p;} function set_p(v):Int {return _p = v;} p += 16; p", 32, null, true);
		assertScript("@:isVar var m(get, set):String = 'hscript'; function get_m() return m; function set_m(v) return m = v; m = 'hscript-improved'; m", 'hscript-improved', null, true);
		assertScript("class M { public static var allow(get, never):Bool; private static function get_allow():Bool return true;} M.allow;", true, null, true);
	}

	function testEnum() {
		assertScript("enum E {INTEGER(i:Int); DECIMAL(f:Float); NULL;} var r = switch(E.INTEGER(10)) {case E.INTEGER(i): i; default: null;}; r", 10, null, true);
		assertScript("enum abstract HttpStatus(Int) { var NOTFOUND = 404; var OK = 200; } var s = HttpStatus.OK; s", 200, null, true);
		// for implicit int vals
		assertScript("enum abstract Numeric(Int) { var ZERO = 0; var TEN = 10; var ELEVEN; } Numeric.ELEVEN", 11);
	}

	function testCast() {
		assertScript('var a = cast b; a', 10, {b: 10});
		assertScript('cast(m, Map).get(1)', 64, {m: [1 => 64]}, true);
	}

	function testSwitchGuards() {
		assertScript('var a = 10; switch(b) {case 20 if(a > 10): a = 20; case 20: a = 5;}; a', 5, {b: 20});
		assertScript('enum TP { NUM(n:Float); STR(s:String); } var t = switch( TP.STR("abc") ) { case TP.STR(str) if(StringTools.contains(str, "a")): str; default: null; }; t', "abc", {"StringTools": StringTools}, true);
		assertScript('var a = 0xFF; var b = 0x101; var r = switch( c ) { case a if(a > c): a; case b if(b < c): b; default: 0x00;}; r', 0x00, {c: 0x100});
	}

	function testRegex() {
		assertScript('var email = ~/[A-Z0-9._%-]+@[A-Z0-9.-]+\\.[A-Z][A-Z][A-Z]*/i; email.match("support@codenamecrew.org")', true, null, false, true);
		assertScript('var r = ~/Hello your Computer has ([0-9]+) virus/; r.match(str); r.matched(1)', "10", {str: "Hello your Computer has 10 virus"}, false, true);
	}

	function testBypassAccessor() {
		final vars = {"BypassAccessor": TestBypassAccessor};
		assertScript('var a = new BypassAccessor(); @:bypassAccessor { a.a = "hii"; } a.amt', 0, vars);
		assertScript('var a = new BypassAccessor(); a.a = "hii"; a.amt', 1, vars);
		
		assertScript('function a() { @:bypassAccessor { return 1; }} a(); var b = new BypassAccessor(); b.a = "c"; b.amt', 1, vars);
		assertScript('while (true) { @:bypassAccessor { break; }} var b = new BypassAccessor(); b.a = "c"; b.amt', 1, vars);	
	}

	function testImportBlacklist() {
		hscript.Config.IMPORT_BLACKLIST.push("sys");
		hscript.Config.IMPORT_BLACKLIST.push("Sys");
		assertScript("var FileClass = null; try { var FileClass = sys.io.File; } catch(e:Dynamic) {}; FileClass", null, null, true);
		assertScript("try { import Sys; } catch(e:Dynamic) {var Sys = null;}; Sys?.getCwd()", null);
		// local import blacklist
		assertScript("var strMap = try new haxe.ds.IntMap<Dynamic>() catch(e:Dynamic) null; strMap?.get(0)", null, null, false, false, ["haxe.ds.IntMap"]);
	}

	function testLambda() {
		assertScript("var f = (a, b) -> return a + b; f(16, 16)", 32);
		assertScript("var f = (a, b) -> {return a * b;}; f(16, 2)", 32);
		assertScript("var obj = {f1: () -> {return 32;}, f2: () -> {return 2;}}; obj.f1() * obj.f2()", 64);
		assertScript("TestLambdaClass.makeNumber(() -> {return 128;})", 128, {"TestLambdaClass": TestLambdaClass});
		assertScript("TestLambdaClass.makeSum((a, b) -> {return a + (b*2);}, 8, 16)", 40, {"TestLambdaClass": TestLambdaClass});
	}

	function testClassPathAccess() {
		assertScript("haxe.Json.stringify({name: 'hscript'})", '{"name":"hscript"}');
		assertScript('hscript.utils.UsingHandler.defaultExtension.exists("StringTools")', true);
		assertScript('hscript.Const.CNull', hscript.Expr.Const.CNull);
		assertScript('TestClass.DEFAULT_NUM', 0xFF);
		assertScript('TestEnum.ONE', TestEnum.ONE);
	}

	function testThrowDoesntLeakParam() {
		assertScript('
			function a(b) {
				var b = 12;
				throw "sure";
			}

			var b = 1;
			try {
				a(621);
			} catch (e) {}
			b;
		', 1);
	}

	static function main() {
		#if ((haxe_ver < 4) && php)
		// uncaught exception: The each() function is deprecated. This message will be suppressed on further calls (errno: 8192)
		// in file: /Users/travis/build/andyli/hscript/bin/lib/Type.class.php line 178
		untyped __php__("error_reporting(E_ALL ^ E_DEPRECATED);");
		#end

		var runner = new TestRunner();
		runner.add(new TestHScript());
		//runner.add(new TestHScript(true)); // TODO: JS Interp
		var succeed = runner.run();

		#if sys
			Sys.exit(succeed ? 0 : 1);
		#elseif flash
			flash.system.System.exit(succeed ? 0 : 1);
		#else
			if (!succeed)
				throw "failed";
		#end
	}

}

@:build(hscript.macros.ClassExtendMacro.build())
class TestClass {
	public static var DEFAULT_NUM:Int = 0xFF;
	private var a:Int;
	private var b:Int;
	public function new(a:Int, b:Int) {
		this.a = a;
		this.b = b;
	}

	public function getSum() {
		return a + b;
	}

	public function getCustomSum(func:Void->Int):Int{
		return func();
	}
}

class TestBypassAccessor {
	public var a(default, set):String = "";
	public var amt = 0;
	function set_a(v) {
		amt++;
		return a = v;
	}
	function new() {}
}

class TestLambdaClass {
	public static function makeNumber(f:Void->Int):Int {
		return f();
	}

	public static function makeSum(f:Int->Int->Int, a:Int, b:Int):Int {
		return f(a, b);
	}
}

@:keep
enum TestEnum {
	ONE;
	TWO;
}