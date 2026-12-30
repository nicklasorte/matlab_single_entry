function h = file_sha256_rev1(file)
%FILE_SHA256_REV1 SHA-256 of a file's bytes, as 64 lowercase hex digits.
%   h = FILE_SHA256_REV1(file) returns a string. The Rev folder record and
%   each cell_sim_data row hold the tower file's hash, so a changed tower
%   file is seen even when its name and date stay the same.
%
%   Errors: agg:Hash (the file can't be opened).
%
%   Built-ins: fopen, fread, java.security.MessageDigest. MATLAB has no
%   documented file hash function, and keyHash changes between sessions.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    file (1, 1) string {mustBeFile}
end
id = fopen(file, "r");
if id < 0
    error("agg:Hash", "Can't open %s.", file);
end
done = onCleanup(@() fclose(id));
md = java.security.MessageDigest.getInstance("SHA-256");
while true                                    % 8 MB at a time, so a large file doesn't fill memory
    bytes = fread(id, 2^23, "*uint8");
    if isempty(bytes)
        break
    end
    md.update(bytes);
end
d = typecast(md.digest(), "uint8");
h = string(lower(reshape(dec2hex(d, 2).', 1, [])));
end
