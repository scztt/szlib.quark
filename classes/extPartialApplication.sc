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
		var innerFunc = this;
		var boundArgs = (kwargs ? []).asDict;
		// argument names the caller still needs to supply, in original order
		var remaining = innerFunc.def.argNames.asArray.reject { |name|
			boundArgs.includesKey(name)
		};

		^{
			|...callArgs, callKwargs|
			var envir = ().putAll(boundArgs);
			// positional call args fill the remaining names in order
			remaining.do { |name, i|
				callArgs[i] !? { envir[name] = callArgs[i] };
			};
			// keyword call args override
			(callKwargs ? []).pairsDo { |name, value| envir[name] = value };
			// valueWithEnvir supplies the function's own defaults for absent keys
			innerFunc.valueWithEnvir(envir);
		}
	}
}
