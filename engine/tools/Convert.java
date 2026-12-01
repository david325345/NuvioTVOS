import java.io.File;
import java.lang.reflect.Method;

/**
 * Runs only the engine's DEX converter on one .cs3 (none of the extension's code runs) and prints its
 * notes: what CI checks the converter with, in a heap the size of the Apple TV's (-Xmx512m).
 *
 * usage: java -cp <this>:<engine jars> Convert <extension.cs3> <cache dir>
 */
public class Convert {
    public static void main(String[] args) throws Exception {
        Class<?> dex2jar = Class.forName("dev.akash.cs3engine.jvm.Dex2Jar");
        Object instance = dex2jar.getField("INSTANCE").get(null);
        Method convert = null;
        for (Method method : dex2jar.getMethods()) {
            if (method.getName().equals("convert") && method.getParameterCount() == 2) convert = method;
        }
        long start = System.nanoTime();
        Object result = convert.invoke(instance, new File(args[0]), new File(args[1]));
        Object notes = result.getClass().getMethod("notes").invoke(result);
        System.out.println(new File(args[0]).getName() + ": " + notes + " in " + (System.nanoTime() - start) / 1_000_000 + " ms");
    }
}
