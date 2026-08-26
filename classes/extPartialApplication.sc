/*
extPartialApplication : Function.partialApplication

Returns a new function with some of the receiver's named arguments already
bound. The returned function takes only the arguments that were NOT supplied
here, and forwards them (along with the bound values) to the original.

	f = { |a, b, c| [a, b, c] };
	g = f.partialApplication(a: 1, c: 3);  // g expects only `b`
	g.(b: 2);                              // => [1, 2, 3]
	g.(20);                                // => [1, 20, 3]

Bindings may be supplied positionally (mapped onto the receiver's argument
names in order) or by keyword; keyword bindings override positional ones.
Unbound arguments fall back to the original function's default values.

	f.partialApplication(1).(b: 2, c: 3);  // a=1 positionally => [1, 2, 3]
	f.partialApplication(1, c: 3).(20);    // a=1, c=3; b=20   => [1, 20, 3]

Implementation note: keyword arguments are only captured by a trailing `kwargs`
parameter -- a lone `...args` would silently DROP them. So positional bindings
arrive in `args` and keyword bindings in `kwargs` (a flat [\name, val, ...] pair
array).
*/
+ Function {
	partialApplication {
		|...args, kwargs|
		var innerFunc = this;
		var argNames = innerFunc.def.argNames.asArray;
		var boundArgs = ();
		var remaining;

		// positional bindings map onto the receiver's arg names in order
		args.do { |value, i| argNames[i] !? { boundArgs[argNames[i]] = value } };
		// keyword bindings bind by name and override any positional
		(kwargs ? []).pairsDo { |name, value| boundArgs[name] = value };

		// argument names the caller still needs to supply, in original order
		remaining = argNames.reject { |name| boundArgs.includesKey(name) };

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
