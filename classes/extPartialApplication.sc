/*
extPartialApplication : Function.partialApplication

Returns a new function with some of the receiver's named arguments already
bound. The returned function takes only the arguments that were NOT supplied
here, and forwards them (along with the bound values) to the original.

	f = { |a, b, c| [a, b, c] };
	g = f.partialApplication(a: 1, c: 3);  // g expects only `b`
	g.(b: 2);                              // => [1, 2, 3]
	g.(20);                                // => [1, 20, 3]

Bindings are looked up by argument name, so they must be passed as keyword
arguments. Unbound arguments fall back to the original function's default
values.

Implementation note: a method whose only variadic parameter is `...args`
silently DROPS keyword arguments -- they are only captured by a trailing
`kwargs` parameter. So the bindings arrive in `kwargs` (a flat [\name, val, ...]
pair array), not in `args`.
*/
+ Function {
	partialApplication {
		|...args, kwargs|
		var factory, argNames, boundArgs;

		// keyword bindings arrive in kwargs as a flat [\name, value, ...] array
		boundArgs = (kwargs ? []).asDict;
		argNames = Array.newFrom(this.def.argNames);
		argNames = argNames.removeAll(boundArgs.keys);

		factory = "{
			|innerFunc, argsDict|
			argsDict = innerFunc.def.makeEnvirFromArgs.putAll(argsDict);
			{
				%
				var finalArgsDict = argsDict.copy.putPairs([%]);
				innerFunc.valueWithEnvir(finalArgsDict);
			}
		}".format(
			argNames.notEmpty.if("|" ++ argNames.join(", ") ++ "|", ""),
			argNames.collect({
				|a|
				"'%', %".format(a, a)
			}).join(", ")
		).interpret;

		^factory.(this, boundArgs)
	}
}
