function save_atomic_rev1(file, s)
%SAVE_ATOMIC_REV1 Save a struct's fields to a .mat file that readers never see half written.
%   SAVE_ATOMIC_REV1(file, s) writes the fields of s to a temporary file in
%   the same folder, then renames it into place. It tries 10 times.
%
%   Built-ins: save, java.nio.file.Files.move with ATOMIC_MOVE. movefile
%   isn't atomic: another server can find the file missing.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    file (1, 1) string
    s (1, 1) struct
end
n_try = 10;
for t = 1:n_try
    tmp = string(tempname(fileparts(file))) + ".part.mat";
    try
        save(tmp, "-struct", "s");
        opt = javaArray("java.nio.file.CopyOption", 2);
        opt(1) = java.nio.file.StandardCopyOption.REPLACE_EXISTING;
        opt(2) = java.nio.file.StandardCopyOption.ATOMIC_MOVE;
        java.nio.file.Files.move(java.io.File(tmp).toPath(), java.io.File(file).toPath(), opt);
        return
    catch e
        if isfile(tmp)
            delete(tmp);
        end
        if t == n_try
            error("agg:Save", "Couldn't write %s after %d tries: %s", file, n_try, e.message);
        end
        pause(0.2*t);
    end
end
end
