import java.io.File;
import java.util.*;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;
import org.objectweb.asm.*;

/**
 * Checks that every Compose member converted extensions use (androidx.compose, androidx.activity.compose) is in the
 * engine's jars, with its exact signature: the Compose stand-in's coverage. Exits 1 when one is missing.
 *
 *   java -cp asm.jar:. ComposeCheck <engine jar folder> <converted classes.jar>...
 */
public class ComposeCheck {
    static final Map<String, byte[]> engine = new HashMap<>();

    static final class Ref {
        final String owner, name, desc;
        final boolean field;
        final Set<String> plugins = new TreeSet<>();
        Ref(String owner, String name, String desc, boolean field) { this.owner = owner; this.name = name; this.desc = desc; this.field = field; }
    }

    public static void main(String[] args) throws Exception {
        for (File jar : Objects.requireNonNull(new File(args[0]).listFiles((dir, name) -> name.endsWith(".jar")))) read(jar, engine);
        TreeMap<String, Ref> used = new TreeMap<>();
        for (int i = 1; i < args.length; i++) {
            Map<String, byte[]> classes = new HashMap<>();
            read(new File(args[i]), classes);
            String plugin = args[i];
            for (byte[] bytes : classes.values()) {
                new ClassReader(bytes).accept(new ClassVisitor(Opcodes.ASM9) {
                    @Override public MethodVisitor visitMethod(int access, String name, String desc, String sig, String[] ex) {
                        return new MethodVisitor(Opcodes.ASM9) {
                            @Override public void visitMethodInsn(int op, String owner, String n, String d, boolean itf) { note(owner, n, d, false); }
                            @Override public void visitFieldInsn(int op, String owner, String n, String d) { note(owner, n, d, true); }
                            void note(String owner, String n, String d, boolean field) {
                                if (!owner.startsWith("androidx/compose/") && !owner.startsWith("androidx/activity/compose/")) return;
                                used.computeIfAbsent(owner + "." + n + (field ? ":" : "") + d, k -> new Ref(owner, n, d, field)).plugins.add(plugin);
                            }
                        };
                    }
                }, 0);
            }
        }
        int missing = 0;
        for (Map.Entry<String, Ref> entry : used.entrySet()) {
            Ref ref = entry.getValue();
            if (!has(ref.owner, ref.name, ref.desc, ref.field, new HashSet<>())) {
                missing++;
                System.out.println("MISSING " + entry.getKey() + "  (" + String.join(", ", ref.plugins) + ")");
            }
        }
        System.out.println(used.size() + " Compose members used, " + missing + " missing");
        if (missing > 0) System.exit(1);
    }

    static void read(File jar, Map<String, byte[]> into) throws Exception {
        try (ZipFile zip = new ZipFile(jar)) {
            for (Enumeration<? extends ZipEntry> e = zip.entries(); e.hasMoreElements();) {
                ZipEntry entry = e.nextElement();
                if (entry.getName().endsWith(".class")) into.putIfAbsent(entry.getName().replace(".class", ""), zip.getInputStream(entry).readAllBytes());
            }
        }
    }

    static boolean has(String owner, String name, String desc, boolean field, Set<String> seen) {
        if (!seen.add(owner)) return false;
        byte[] bytes = engine.get(owner);
        if (bytes == null) return false;
        boolean[] found = {false};
        List<String> supers = new ArrayList<>();
        new ClassReader(bytes).accept(new ClassVisitor(Opcodes.ASM9) {
            @Override public void visit(int v, int a, String n, String sig, String sup, String[] itfs) {
                if (sup != null) supers.add(sup);
                if (itfs != null) supers.addAll(Arrays.asList(itfs));
            }
            @Override public FieldVisitor visitField(int a, String n, String d, String s, Object v) {
                if (field && n.equals(name) && d.equals(desc)) found[0] = true;
                return null;
            }
            @Override public MethodVisitor visitMethod(int a, String n, String d, String s, String[] e) {
                if (!field && n.equals(name) && d.equals(desc)) found[0] = true;
                return null;
            }
        }, ClassReader.SKIP_CODE);
        if (found[0]) return true;
        for (String s : supers) if (has(s, name, desc, field, seen)) return true;
        return false;
    }
}
