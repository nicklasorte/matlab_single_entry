function tf = claim_is_dead_rev1(claim)
%CLAIM_IS_DEAD_REV1 True when the server that made a claim has stopped.
%   tf = CLAIM_IS_DEAD_REV1(claim) reads a file made by claim_take_rev1. It
%   is true when
%     - the file says FAILED (the job stopped with an error)
%     - it names this computer, and a process that isn't running
%     - it names this very process: a run stopped with Ctrl+C. One MATLAB
%       process does one job at a time (don't use a thread-based pool)
%   A claim from another computer, or one that can't be read, is never dead
%   here: this computer can't know.
%
%   Built-ins: java.lang.ProcessHandle (Java 9 or later).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    claim (1, 1) string
end
tf = false;
if ~isfile(claim)
    return
end
try
    text = string(fileread(claim));
catch
    return                                         % another server may be writing or deleting it
end
if contains(text, "FAILED")
    tf = true;
    return
end
host = claim_host_rev1();
tok = regexp(text, "^(.*), process (\d+), ", "tokens", "once");
if isempty(tok) || tok(1) ~= host || host == "unknown host"
    return
end
pid = double(tok(2));
tf = pid == feature("getpid") || ~javaMethod("of", "java.lang.ProcessHandle", pid).isPresent();
end
