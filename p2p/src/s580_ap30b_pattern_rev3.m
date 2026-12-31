function [g_dbi, p] = s580_ap30b_pattern_rev3(phi_deg, gmax_dbi, efficiency)
%S580_AP30B_PATTERN_REV3 BR reference earth station pattern APEREC015V01, for many dishes at once.
%   g_dbi = s580_ap30b_pattern_rev3(phi_deg, gmax_dbi, efficiency) returns
%   the co-polar gain in dBi at off-axis angles phi_deg (0 to 180 deg) for
%   the ITU-R BR pattern APEREC015V01: the Appendix 30B reference earth
%   station pattern (Rec. ITU-R S.580-6 for D/lambda >= 50), extended for
%   D/lambda < 50 as in Appendix 8, beyond 20 deg as in Rec. ITU-R S.465-5,
%   and in the main lobe as in Appendix 7.
%
%   Sizes: the three inputs combine by implicit expansion, like + and .*.
%   For P dishes at N angles, give phi_deg as N-by-1 or N-by-P, and
%   gmax_dbi and efficiency as 1-by-P or scalar. One call can mix dishes
%   from all three D/lambda ranges.
%
%   D/lambda comes from gmax_dbi and efficiency:
%       D/lambda = sqrt(10^(Gmax/10) / (efficiency*pi^2))
%   efficiency defaults to 0.7, as in the BR software.
%
%   [g_dbi, p] = s580_ap30b_pattern_rev3(...) also returns a struct with
%   d_lambda, g1_dbi, phi_m_deg, phi_r_deg, phi_b_deg, and branch, each the
%   size of gmax_dbi and efficiency together (phi_b_deg is one number).
%
%   Example:
%       g = s580_ap30b_pattern_rev3((0:0.1:180).', [28 44 60]);
%
%   Errors: s580:GmaxBelowG1 and s580:PhibBelowPhir, the BR's own checks.
%   One bad dish stops the call, and the message gives its position.
%
%   Rev3 gives the same bits as rev2, which takes one dish. No toolbox.
%   Considered: phased.CustomAntennaElement and Antenna Toolbox reflector
%   objects; neither implements this regulatory envelope.

arguments
    phi_deg double {mustBeInRange(phi_deg, 0, 180)}
    gmax_dbi double {mustBeFinite}
    efficiency double {mustBeInRange(efficiency, 0, 1, "exclude-lower")} = 0.7
end

% One value for each dish
% EQ: D/lambda = sqrt(10^(Gmax/10) / (efficiency * pi^2))
d_lambda = sqrt(10.^(gmax_dbi/10) ./ (efficiency * pi^2));
gmax_dbi = gmax_dbi + zeros(size(d_lambda));
small = d_lambda < 50;
large = d_lambda >= 100;
middle = ~small & ~large;
g1 = 2 + 15*log10(d_lambda);
g1(middle) = -21 + 25*log10(d_lambda(middle));
g1(large) = -1 + 15*log10(d_lambda(large));
phi_r = 100 * (1 ./ d_lambda);
phi_r(large) = 15.85 * d_lambda(large).^-0.6;
phi_b = 10^(42/25);  % 47.86 deg

% BR validation errors
k = find(gmax_dbi < g1, 1);
if ~isempty(k)
    error("s580:GmaxBelowG1", ...
        "Dish %d: Gmax (%.2f dBi) is less than G1 (%.2f dBi). Square root of negative value.", k, gmax_dbi(k), g1(k));
end
k = find(phi_b < phi_r, 1);
if ~isempty(k)
    error("s580:PhibBelowPhir", ...
        "Dish %d: Phib (%.2f deg) is less than Phir (%.2f deg).", k, phi_b, phi_r(k));
end
phi_m = 20 * (1 ./ d_lambda) .* sqrt(gmax_dbi - g1);

% Every angle of every dish: fill with the main lobe, then replace the rest
% EQ: main lobe gain (dBi) = Gmax - 2.5e-3 * (D/lambda * phi)^2, with phi in deg
g_dbi = gmax_dbi - 2.5e-3 * (d_lambda .* phi_deg).^2;
sz = size(g_dbi);
full = @(x) x + zeros(sz);
phi = full(phi_deg);
x = full(g1);
in_g1 = phi >= phi_m & phi < phi_r;
g_dbi(in_g1) = x(in_g1);
side = phi >= max(phi_m, phi_r) & phi < phi_b;
back = phi >= max(phi_m, phi_b);
% EQ: side lobes for D/lambda >= 50: 29 - 25*log10(phi) dBi up to 19.95 deg, then the smaller of
% -3.5 and 32 - 25*log10(phi) dBi, and -10 dBi past phi_b
s = side & ~small & phi <= 19.95;
g_dbi(s) = 29 - 25*log10(phi(s));
s = side & ~small & phi > 19.95;
g_dbi(s) = min(-3.5, 32 - 25*log10(phi(s)));
g_dbi(back & ~small) = -10;
if any(small, "all")
    % EQ: side lobes for D/lambda < 50: 52 - 10*log10(D/lambda) - 25*log10(phi) dBi, and 10 -
    % 10*log10(D/lambda) dBi past phi_b
    x = full(10*log10(d_lambda));
    s = side & small;
    g_dbi(s) = 52 - x(s) - 25*log10(phi(s));
    s = back & small;
    g_dbi(s) = 10 - x(s);
end

if nargout > 1
    branch = repmat("50 <= D/lambda < 100", size(d_lambda));
    branch(small) = "D/lambda < 50";
    branch(large) = "D/lambda >= 100";
    p = struct("d_lambda", d_lambda, "g1_dbi", g1, "phi_m_deg", phi_m, ...
        "phi_r_deg", phi_r, "phi_b_deg", phi_b, "branch", branch);
end
end
