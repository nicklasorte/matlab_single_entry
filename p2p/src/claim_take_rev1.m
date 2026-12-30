function ok = claim_take_rev1(claim)
%CLAIM_TAKE_REV1 Create a claim file, so that one server at a time does a job.
%   ok = CLAIM_TAKE_REV1(claim) is true when this call created the file, and
%   false when it was already there. The file names the computer, the
%   process, and the time. Any other failure, such as a folder that can't be
%   written, is an error: it isn't another server.
%
%   Errors: agg:Claim.
%
%   Built-ins: java.nio.file.Files.createFile, which fails when the file
%   exists. fopen considered; it can't tell a new file from an old one.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    claim (1, 1) string
end
ok = true;
try
    java.nio.file.Files.createFile(java.io.File(char(claim)).toPath(), javaArray("java.nio.file.attribute.FileAttribute", 0));
catch e
    if isa(e, "matlab.exception.JavaException") && isa(e.ExceptionObject, "java.nio.file.FileAlreadyExistsException")
        ok = false;
        return
    end
    error("agg:Claim", "Can't write %s. Check that the folder exists and can be written.", claim);
end
id = fopen(claim, "w");
if id > 0
    fprintf(id, "%s, process %d, %s\n", claim_host_rev1(), feature("getpid"), string(datetime("now", Format="yyyy-MM-dd HH:mm:ss")));
    fclose(id);
end
end
