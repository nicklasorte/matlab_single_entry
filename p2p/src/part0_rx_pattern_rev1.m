function [custom_antenna_pattern, rx_pattern] = part0_rx_pattern_rev1(app, temp_single_cell_sim_data, data_header, FreqMHz)
%PART0_RX_PATTERN_REV1 Receive antenna gain by azimuth for every normalized pattern name.
%   [custom_antenna_pattern, rx_pattern] = PART0_RX_PATTERN_REV1(app,
%       temp_single_cell_sim_data, data_header, FreqMHz)
%   returns the receive antenna's gain on part 0's azimuth grid (0:0.1:359.9
%   degrees plus the exact gs_azimuth, as part0_f1245_pattern_rev1) for the
%   row's Antenna_Pattern_Str (PLAN_antenna_backlobe.md):
%     itu_antenna_f1245   ITU-R F.1245-3 average pattern (today's default):
%                         exactly part0_f1245_pattern_rev1's table
%     itu_antenna_f699    ITU-R F.699-9 peak envelope (antenna_f699_rev1)
%     fcc_101_115_cat_a   the base pattern capped at Gmax minus the 47 CFR
%                         101.115 Category A suppression (6,875-7,125 MHz),
%                         only for antennas that meet Category A (gain of
%                         38 dBi or more, or a beamwidth of 2.2 degrees or
%                         less; Nick, 2026-12-22); others keep the base
%     ntia_5_3_5          the base capped at Gmax minus NTIA Manual Table
%                         5.3.5 (7.125-8.5 GHz), Category B for dishes under
%                         1.2 m, otherwise Category A
%     manufacturer_fb     the base capped at Gmax minus the row's ant_fb_db
%                         from fb_from_deg (default 140) to 180 degrees; F/B
%                         is defined at 180 +/- 40 degrees (Nick, 2026-12-22)
%   The base for the caps is the row's pattern_base (default
%   itu_antenna_f1245; itu_antenna_f699 allowed). The caps never raise the
%   base and leave the main lobe (under 5 degrees) unchanged, so the peak
%   stays rx_ant_gain_mb and part 0's normalization (gain minus peak) works
%   for every name. Appendix 8 keeps its own unnormalized branch in part 0,
%   so it can't be a base here (RP-10). Like the F.1245 branch, this path
%   ignores gs_elevation and tf_ant_square (both 0 by default).
%
%   A manufacturer_fb row whose ant_fb_db is [] (a blank extra column), NaN,
%   or missing uses the base pattern and records fallback = true.
%   p2p_cell_sim_data_rev1 normally fills ant_fb_db for every row (the table
%   mean for models not in the table), so this fallback means no table was
%   given.
%
%   A blank diameter takes D/lambda from the gain (20 log10(D/lambda) =
%   G - 7.7, F.1245-3 and F.699-9 notes), and the NTIA category uses the
%   diameter that implies (RP-12).
%
%   Outputs
%     custom_antenna_pattern  [azimuth_deg gain_dbi], sorted azimuth
%     rx_pattern              struct: requested, used, base, fallback,
%                             cap_applied, category ("" or "A"/"B"),
%                             fb_db (NaN unless used), fb_from_deg,
%                             back_gain_dbi (gain 180 degrees off
%                             boresight), phi_deg and gain_phi_dbi (the
%                             pattern against angle, 0:0.1:180, for plots)
%
%   Errors: p2p:Part0Pattern (an unknown name or base, an Appendix 8 base,
%   a missing or non-numeric required value).
%   Built-ins: the library's antenna_f1245_rev1, antenna_f699_rev1,
%   antenna_suppression_cap_rev1 (discretize, min), and
%   antenna_suppression_table_rev1; mod and abs to fold azimuth.
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    temp_single_cell_sim_data cell
    data_header cell
    FreqMHz (1, 1) double {mustBePositive, mustBeFinite}
end
names = ["itu_antenna_f1245", "itu_antenna_f699", "fcc_101_115_cat_a", "ntia_5_3_5", "manufacturer_fb"];
requested = text_value(temp_single_cell_sim_data, data_header, "Antenna_Pattern_Str", "");
if ~ismember(requested, names)
    error("p2p:Part0Pattern", "Part 0: pattern %s is not one of %s.", requested, strjoin(names, ", "));
end
gmax = number_value(temp_single_cell_sim_data, data_header, "rx_ant_gain_mb", true);
gs_azimuth = mod(number_value(temp_single_cell_sim_data, data_header, "gs_azimuth", true), 360);
d_m = number_value(temp_single_cell_sim_data, data_header, "ant_diamter_m", false);
bw = number_value(temp_single_cell_sim_data, data_header, "ant_hor_beamwidth", false);
f = FreqMHz;
phi_deg = 0:0.1:180;

if requested == "itu_antenna_f1245" || requested == "itu_antenna_f699"
    base = requested;
else
    base = text_value(temp_single_cell_sim_data, data_header, "pattern_base", "itu_antenna_f1245");
    if base == "itu_antenna_appendix8_annex3"
        error("p2p:Part0Pattern", "Part 0: pattern_base can't be itu_antenna_appendix8_annex3 (part 0 doesn't normalize it; RP-10).");
    end
    if ~ismember(base, ["itu_antenna_f1245", "itu_antenna_f699"])
        error("p2p:Part0Pattern", "Part 0: pattern_base %s is not itu_antenna_f1245 or itu_antenna_f699.", base);
    end
end

% The base on part 0's azimuth grid, and against angle for the record
if base == "itu_antenna_f1245"
    custom_antenna_pattern = part0_f1245_pattern_rev1(app, temp_single_cell_sim_data, data_header, f);
    base_fn = @(p) f1245(p, gmax, f, d_m);
else
    azimuth_deg = unique([(0:0.1:359.9).'; gs_azimuth]);
    base_fn = @(p) f699(p, gmax, f, d_m);
    custom_antenna_pattern = [azimuth_deg, base_fn(fold(azimuth_deg, gs_azimuth))];
end
phi_grid = fold(custom_antenna_pattern(:, 1), gs_azimuth);
rx_pattern = struct(requested=requested, used=requested, base=base, fallback=false, cap_applied=false, ...
    category="", fb_db=NaN, fb_from_deg=NaN, back_gain_dbi=NaN, phi_deg=phi_deg, gain_phi_dbi=[]);

% The cap, if any: suppression edges (degrees) and values (dB below the main beam)
edges = [];
supp = [];
% BRANCH: requested selects a suppression cap on the base pattern. The two ITU-R names have no cap
switch requested
    case "fcc_101_115_cat_a"
        if gmax >= 38 || (isfinite(bw) && bw <= 2.2)      % 47 CFR 101.115(b)(1): beamwidth or gain
            [edges, supp, rx_pattern.category] = antenna_suppression_table_rev1("fcc_101_115_cat_a", effective_d(d_m, gmax, f));
        else
            rx_pattern.used = base;                       % not Category A: no cap, so the base applies (red team RT-07)
        end
    case "ntia_5_3_5"
        [edges, supp, rx_pattern.category] = antenna_suppression_table_rev1("ntia_5_3_5", effective_d(d_m, gmax, f));
    case "manufacturer_fb"
        fb = number_value(temp_single_cell_sim_data, data_header, "ant_fb_db", false);
        from = number_value(temp_single_cell_sim_data, data_header, "fb_from_deg", false);
        if isnan(from)
            from = 140;
        end
        if from < 5 || from >= 180                        % the caps never touch angles under 5 degrees (red team RT-01)
            error("p2p:Part0Pattern", "fb_from_deg is %g degrees; it must be at least 5 and under 180.", from);
        end
        % BRANCH: no front-to-back ratio in the row means no cap, so the base pattern applies
        if isnan(fb)
            rx_pattern.used = base;
            rx_pattern.fallback = true;
        else
            edges = [from 180];
            supp = fb;
            rx_pattern.fb_db = fb;
            rx_pattern.fb_from_deg = from;
        end
end
gain_phi = base_fn(phi_deg);
if ~isempty(edges)
    custom_antenna_pattern(:, 2) = antenna_suppression_cap_rev1(phi_grid, custom_antenna_pattern(:, 2), gmax, edges, supp);
    gain_phi = antenna_suppression_cap_rev1(phi_deg, gain_phi, gmax, edges, supp);
    rx_pattern.cap_applied = true;
end
rx_pattern.gain_phi_dbi = gain_phi;
rx_pattern.back_gain_dbi = gain_phi(end);
end

function phi = fold(azimuth_deg, gs_azimuth)
% Angle off the main beam (deg), 0 to 180
phi = abs(mod(azimuth_deg - gs_azimuth + 180, 360) - 180);
end

function g = f1245(phi, gmax, f, d_m)
% ITU-R F.1245 gain (dBi). A NaN diameter lets the library take D/lambda from the gain
if isnan(d_m)
    g = antenna_f1245_rev1(phi, gmax, f);
else
    g = antenna_f1245_rev1(phi, gmax, f, d_m=d_m);
end
end

function g = f699(phi, gmax, f, d_m)
% ITU-R F.699 gain (dBi). A NaN diameter lets the library take D/lambda from the gain
if isnan(d_m)
    g = antenna_f699_rev1(phi, gmax, f);
else
    g = antenna_f699_rev1(phi, gmax, f, d_m=d_m);
end
end

function d = effective_d(d_m, gmax, f)
% The diameter, or the one the gain implies (20 log10(D/lambda) = G - 7.7)
d = d_m;
if isnan(d)
    d = 10^((gmax - 7.7)/20) * 299.792458 / f;
end
end

function v = number_value(row, header, name, required)
% A numeric cell: [] or NaN or a missing column is NaN (RP-03); required stops on NaN
idx = find(matches(string(header), name));
if numel(idx) > 1
    error("p2p:Part0Pattern", "cell_sim_data has %d %s columns.", numel(idx), name);
end
v = NaN;
if ~isempty(idx) && ~isempty(row{idx})
    x = row{idx};
    if ~(isnumeric(x) && isscalar(x)) || isinf(x)
        error("p2p:Part0Pattern", "%s must be a finite number or blank.", name);
    end
    v = double(x);
end
if required && isnan(v)
    error("p2p:Part0Pattern", "%s must be a finite number.", name);
end
end

function v = text_value(row, header, name, default)
% Text from the named column, or the default when the column is missing or blank
idx = find(matches(string(header), name));
if numel(idx) > 1
    error("p2p:Part0Pattern", "cell_sim_data has %d %s columns.", numel(idx), name);
end
v = string(default);
if ~isempty(idx) && ~isempty(row{idx})
    x = string(row{idx});
    if ~ismissing(x) && strlength(strtrim(x)) > 0
        v = strtrim(x);
    end
end
end
