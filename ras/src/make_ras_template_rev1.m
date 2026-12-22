function file = make_ras_template_rev1(file, values)
%MAKE_RAS_TEMPLATE_REV1 Write the radio astronomy input workbook, blank or filled.
%   file = MAKE_RAS_TEMPLATE_REV1(file) writes a blank workbook with the
%   sheets README, Run, Locations, Points, Levels, and Places. Optional run
%   values show their defaults; everything else is blank.
%   file = MAKE_RAS_TEMPLATE_REV1(file, values) fills it: values is a struct
%   with any of
%     Run        struct of run values (a list can be a vector)
%     Locations, Points, Levels, Places   tables with those sheets' columns
%   The file must not exist yet.
%
%   Errors: ras:Template (the file exists, or a name that isn't an input).
%
%   Built-ins: writecell.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    file (1, 1) string
    values (1, 1) struct = struct()
end
if isfile(file)
    error("ras:Template", "%s exists; choose a new name.", file);
end
cols = ras_input_columns_rev1();
sheets = unique(cols.sheet, "stable").';
unknown = setdiff(string(fieldnames(values)), sheets);
if ~isempty(unknown)
    error("ras:Template", "Not a sheet: %s.", strjoin(unknown, ", "));
end

% README: what each sheet is for, then every input
limits = strings(height(cols), 1);
ranged = ismember(cols.type, ["number", "list"]);
limits(ranged) = cols.min(ranged) + " to " + cols.max(ranged);
limits(cols.type == "yesno") = "yes or no";
limits(cols.type == "choice") = replace(cols.choices(cols.type == "choice"), " ", " or ");
blank = repmat("uses the default", height(cols), 1);
blank(cols.required) = "not allowed";
blank(~cols.required & isnan(cols.default)) = "allowed";
blank(cols.if_blank ~= "") = cols.if_blank(cols.if_blank ~= "");
top = [
    "Radio astronomy single entry inputs. DRAFT//PRE-DECISIONAL", ""
    "Fill in Run, Locations, and Levels. Points and Places are optional.", ""
    "Run", "One value per row, in column B. Separate a list with spaces."
    "Locations", "One site per row."
    "Points", "One antenna per row, for an array site. A site with rows here is protected at these points instead of its Locations coordinates."
    "Levels", "One protection level per row. Each gets its own zones. Type the published limit, and put any extra protection in offset_below_dB, not in both."
    "Places", "Towns or tower locations where you want the allowed power listed."
    ];
head = ["sheet", "name", "what it is", "unit", "allowed", "if blank"];
body = [cols.sheet, cols.name, cols.help, cols.unit, limits, blank];
top(:, 3:6) = "";
writecell(cellstr([top; repmat("", 1, 6); head; body]), file, Sheet="README");

% Run
r = cols(cols.sheet == "Run", :);
vals = cell(height(r), 1);
given = struct();
if isfield(values, "Run")
    given = values.Run;
    unknown = setdiff(string(fieldnames(given)), r.name);
    if ~isempty(unknown)
        error("ras:Template", "Not a run value: %s.", strjoin(unknown, ", "));
    end
end
for k = 1:height(r)
    if isfield(given, r.name(k))
        vals{k} = as_cell(given.(r.name(k)), r.type(k));
    elseif r.type(k) == "choice" && ~isnan(r.default(k))
        words = split(r.choices(k));
        vals{k} = char(words(r.default(k)));
    elseif ~isnan(r.default(k))
        vals{k} = as_cell(r.default(k), r.type(k));
    else
        vals{k} = '';
    end
end
writecell([{'name', 'value', 'unit', 'what it is'}; cellstr(r.name), vals, cellstr(r.unit), cellstr(r.help)], ...
    file, Sheet="Run");

% Table sheets
for sheet = sheets(sheets ~= "Run")
    w = cols(cols.sheet == sheet, :);
    out = cellstr(w.name).';
    if isfield(values, sheet)
        t = values.(sheet);
        unknown = setdiff(string(t.Properties.VariableNames), w.name);
        if ~isempty(unknown)
            error("ras:Template", "Not a column of %s: %s.", sheet, strjoin(unknown, ", "));
        end
        data = repmat({''}, height(t), height(w));
        for k = 1:height(w)
            if ismember(w.name(k), string(t.Properties.VariableNames))
                v = t.(w.name(k));
                for m = 1:height(t)
                    data{m, k} = as_cell(v(m), w.type(k));
                end
            end
        end
        out = [out; data]; %#ok<AGROW> four sheets
    end
    writecell(out, file, Sheet=sheet);
end
end

function x = as_cell(v, type)
% A value as Excel should show it
if type == "yesno" && (isnumeric(v) || islogical(v))
    words = {'no', 'yes'};
    x = words{1 + (v ~= 0)};
elseif isnumeric(v) && isscalar(v)
    if isnan(v)
        x = '';
    else
        x = v;
    end
elseif isnumeric(v)
    x = char(strjoin(compose("%.15g", v(:)), " "));
else
    x = char(fillmissing(string(v), "constant", ""));
end
end
