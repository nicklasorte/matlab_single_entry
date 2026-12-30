function gain_dbi = sector_gain_rev1(app, az_deg, start_deg, width_deg, off_axis_deg, pattern_dbi)
%SECTOR_GAIN_REV1 Highest receive gain toward each azimuth for a beam that can point anywhere in a sector.
%   gain_dbi = SECTOR_GAIN_REV1(app, az_deg, start_deg, width_deg,
%       off_axis_deg, pattern_dbi) returns the gain (dBi) toward each azimuth
%   in az_deg (degrees clockwise from true north), the size of az_deg. The
%   beam can point at any azimuth from start_deg, clockwise through width_deg.
%     Inside the sector   the largest gain in the pattern
%     Outside             x is the angle to the closer edge. As the beam sweeps,
%                         the off-axis angle covers x through x + width_deg (180
%                         at most). The gain is the largest one there
%   With width_deg 0 that is the pattern itself. With a wider sector, the pattern
%   at x alone isn't enough: it can be a null while a beam aimed farther in puts a
%   side lobe on the transmitter. A running minimum of the pattern would make a
%   zone too small, because it carries the null outward.
%
%   Inputs
%     start_deg      0 to less than 360
%     width_deg      0 (a fixed beam) to 360 (a full sweep)
%     off_axis_deg   the pattern's angles, from 0, strictly increasing, to 180
%     pattern_dbi    the gain at each angle, largest at 0; linear in dB between them. The
%                    pattern is the same on both sides of the beam
%
%   Errors: single_entry:SectorGain.
%   Built-ins: mod, interp1, max.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    az_deg double {mustBeReal, mustBeFinite}
    start_deg (1, 1) double {mustBeReal, mustBeFinite}
    width_deg (1, 1) double {mustBeReal, mustBeFinite}
    off_axis_deg (:, 1) double {mustBeReal, mustBeFinite}
    pattern_dbi (:, 1) double {mustBeReal, mustBeFinite}
end
if start_deg < 0 || start_deg >= 360 || width_deg < 0 || width_deg > 360
    error("single_entry:SectorGain", "The sector starts at %g degrees and is %g degrees wide. The start must be 0 to less than 360, and the width 0 to 360.", ...
        start_deg, width_deg);
end
if numel(off_axis_deg) < 2 || numel(off_axis_deg) ~= numel(pattern_dbi) || off_axis_deg(1) ~= 0 ...
        || off_axis_deg(end) ~= 180 || any(diff(off_axis_deg) <= 0)
    error("single_entry:SectorGain", "The pattern needs one gain for each off-axis angle, and strictly increasing angles from 0 to 180 degrees.");
end
if pattern_dbi(1) < max(pattern_dbi)
    error("single_entry:SectorGain", "The pattern's largest gain must be at 0 degrees, the direction of the beam.");
end
past_start = mod(az_deg(:) - start_deg, 360);           % clockwise from the start
past_start(past_start > 360 - 1e-9) = 0;                % rounding just before the start
inside = past_start <= width_deg + 1e-9;
x = min(past_start - width_deg, 360 - past_start);      % degrees outside the closer edge
x(inside) = 0;
far = min(x + width_deg, 180);
between = -Inf(numel(x), 1);                            % the pattern's own angles that the sweep covers
for first = 1:1000:numel(x)                             % in blocks: azimuths by angles can fill the memory
    k = first:min(first + 999, numel(x));
    g = repmat(pattern_dbi.', numel(k), 1);
    g(off_axis_deg.' < x(k) | off_axis_deg.' > far(k)) = -Inf;
    between(k) = max(g, [], 2);
end
at = @(q) reshape(interp1(off_axis_deg, pattern_dbi, q, "linear"), [], 1);
gain = max([at(x), at(far), between], [], 2);
gain(inside) = max(pattern_dbi);
gain_dbi = reshape(gain, size(az_deg));
end
