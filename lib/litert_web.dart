/// The face is read only on a phone; in a computer browser these stand in, so that the rest of the app is the same.
class InterpreterOptions {
  int threads = 1;
}

class Interpreter {
  static Future<Interpreter> fromAsset(String name, {InterpreterOptions? options}) => throw UnsupportedError('phone only');
  void run(Object input, Object output) => throw UnsupportedError('phone only');
}
