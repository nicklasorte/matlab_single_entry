function label = p2p_trace_rev1(app, msg)
%P2P_TRACE_REV1 A breadcrumb in the app's past text area: the calling function, its line, and a note.
%   label = P2P_TRACE_REV1(app, msg) writes "<function>: Line <n>: <msg>"
%   to the past text area (disp_TextArea_PastText), where <function> and
%   <n> are the caller's name and the line of this call, read from
%   dbstack. That's Nick's way to see where a compiled app is on a server
%   (part 0's labels "Part0 Grid Points: Line 19"), with line numbers
%   that stay right when the code changes. With app = [] it prints to the
%   Command Window. Don't call it inside parfor: workers have no app.
%
%   Built-ins: dbstack (works in compiled apps).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    msg (1, 1) string = ""
end
s = dbstack(1);
if isempty(s)
    label = "(command line)";
else
    label = string(s(1).name) + ": Line " + s(1).line;
end
if msg ~= ""
    label = label + ": " + msg;
end
if isa(app, "double")                     % no app: print here, so code without lib/ on its path still runs
    fprintf("%s\n", label);
else
    disp_TextArea_PastText(app, char(label))
end
end
