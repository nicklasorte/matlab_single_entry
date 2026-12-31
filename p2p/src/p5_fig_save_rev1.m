function file = p5_fig_save_rev1(f, folder, name, note)
%P5_FIG_SAVE_REV1 Add the draft mark and a note to a figure, save it as a PNG, and close it.
%   file = P5_FIG_SAVE_REV1(f, folder, name, note)
%   Built-ins: annotation, exportgraphics.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    f (1, 1) matlab.ui.Figure
    folder (1, 1) string {mustBeFolder}
    name (1, 1) string {mustBeNonzeroLengthText}
    note (1, 1) string
end

annotation(f, "textbox", [0 0 1 0.035], String=strip("DRAFT//PRE-DECISIONAL. " + note), EdgeColor="none", ...
    FontSize=8, Color=[0.3 0.3 0.3], HorizontalAlignment="center");
file = fullfile(folder, name + ".png");
exportgraphics(f, file, Resolution=150);
close(f);
end
