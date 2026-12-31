function [off_mhz, eirp_dbm_mhz] = oobe_eirp_mask_rev1(app, tx_bw_mhz, center_mhz, cond_pwr_dbm, oobe_seg, array)
%OOBE_EIRP_MASK_REV1 Base station EIRP PSD with OOBE limits, by offset from center.
%   [off_mhz, eirp_dbm_mhz] = OOBE_EIRP_MASK_REV1(app, tx_bw_mhz,
%       center_mhz, cond_pwr_dbm, oobe_seg)
%   returns the boresight EIRP power spectral density (dBm/MHz) of an
%   array base station against the one-sided offset from the carrier
%   center (MHz), the arithmetic of calc_oobe_7ghz_rev1 in
%   nicklasorte/7GHz_OOBE_FDR (as reproduced in FDR_itu_337
%   tests/fixture_7ghz_oobe_mask_rev1), with no file output, no plot, and
%   no rounding:
%     - In band (offset <= tx_bw_mhz/2), conducted PSD per element group:
%       cond_pwr_dbm + 10log10(n_trx) - 10log10(tx_bw_mhz)
%     - Out of band, the limit of the OOBE segment that holds the
%       frequency. oobe_seg rows are [f_start_mhz, f_end_mhz, limit_dbm_mhz]
%       (absolute frequency; f_end can be Inf); a frequency f is in a
%       segment when f_start < f <= f_end. When segments overlap, the later
%       row wins, as in the original loop (warning single_entry:OOBEOverlap).
%     - Plus the array gain at that offset:
%       g_elem + 10log10(n_elem_sub) + 10log10(1 + rho*(n_mn - 1)),
%       where rho falls with offset/bandwidth along array.rho_bp.
%   The offsets are 0 to array.df_max_factor*tx_bw_mhz in 1 MHz steps,
%   plus a point on the channel edge and on each segment boundary, and one
%   0.1 MHz past each, all to 1e-9 MHz. The points on the boundaries keep each step in its
%   place when a boundary isn't a whole number of MHz from the center (a
%   275 MHz carrier has its edge 137.5 MHz out); without them the curve
%   would step up to 0.5 MHz early (2026-12-21).
%
%   array (optional struct; defaults are the calc_oobe_7ghz_rev1 values):
%     n_trx 128, g_elem_dbi 6.4, n_elem_sub 6, n_mn 64,
%     rho_bp [0 1; 0.5 1; 1.0 0.125; 1.5 0.063; 2.5 0] (offset/B, rho),
%     df_max_factor 2.5
%
%   Pass the outputs to fdr_mask_from_psd_rev1 (FDR_itu_337) for an FDR
%   transmit curve.
%
%   Errors: single_entry:OOBEMask (an offset falls in no segment, so the
%   PSD there is undefined).
%
%   Built-ins: interp1, unique, round (to 1e-9 MHz), max (last matching
%   segment). Vectorized over offsets and segments.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    tx_bw_mhz (1, 1) double {mustBePositive, mustBeFinite}
    center_mhz (1, 1) double {mustBePositive, mustBeFinite}
    cond_pwr_dbm (1, 1) double {mustBeFinite}
    oobe_seg (:, 3) double {mustBeNonNan}
    array (1, 1) struct = struct()
end

% SOURCE: calc_oobe_7ghz_rev1 (see the help). n_trx: transceivers. g_elem_dbi: element gain (dBi).
% n_elem_sub: elements in a subarray. n_mn: subarrays in the array factor. rho_bp: offset /
% bandwidth, correlation
d = struct(n_trx=128, g_elem_dbi=6.4, n_elem_sub=6, n_mn=64, ...
    rho_bp=[0 1; 0.5 1; 1.0 0.125; 1.5 0.063; 2.5 0], df_max_factor=2.5);
for name = string(fieldnames(d)).'
    if ~isfield(array, name)
        array.(name) = d.(name);
    end
end

edge = center_mhz + tx_bw_mhz/2;
df_max = array.df_max_factor * tx_bw_mhz;
bnd = [edge; oobe_seg(:, 1); oobe_seg(:, 2)];
bnd = bnd(isfinite(bnd) & bnd >= center_mhz & bnd < center_mhz + df_max);
% Offsets to 1e-9 MHz, and every test on offsets, not on frequencies
% recomputed from them: a boundary reached two ways (center + bw/2 - center,
% or a typed segment start) is then one point on the right side of each step
% (red team RT-01, 2026-12-21: 275.2 MHz at 7262.4 MHz stopped with
% single_entry:OOBEMask). Built-ins considered: uniquetol merges near points
% but doesn't fix the comparisons; round(x, 9) fixes both.
snap = @(x) round(x, 9);
bnd_off = snap(bnd - center_mhz);
off_mhz = unique([(0:1:df_max).'; bnd_off; snap(bnd_off + 0.1)]);
f = center_mhz + off_mhz;
half = snap(tx_bw_mhz/2);
seg_off = snap(oobe_seg(:, 1:2) - center_mhz);

psd = NaN(size(off_mhz));
% EQ: in-band PSD (dBm/MHz) = cond_pwr_dbm (dBm) + 10*log10(n_trx) - 10*log10(tx_bw_mhz)
psd(off_mhz <= half) = cond_pwr_dbm + 10*log10(array.n_trx) - 10*log10(tx_bw_mhz);
% Out of band: offsets by segments at once; where segments overlap, the
% last matching row wins (max on the column number of each true entry)
in = off_mhz > half & off_mhz > seg_off(:, 1).' & off_mhz <= seg_off(:, 2).';
hit = sum(in, 2);
[~, last] = max(in .* (1:size(in, 2)), [], 2);
psd(hit > 0) = oobe_seg(last(hit > 0), 3);
if any(hit > 1)
    warning("single_entry:OOBEOverlap", ...
        "OOBE segments overlap from %g to %g MHz; the later segment's limit is used there.", ...
        min(f(hit > 1)), max(f(hit > 1)));
end
if any(isnan(psd))
    error("single_entry:OOBEMask", "No OOBE segment covers %g MHz (offset %g MHz).", ...
        f(find(isnan(psd), 1)), off_mhz(find(isnan(psd), 1)));
end

% ASSUMPTION: the correlation between transceivers falls with offset, so the array gain drops
% outside the channel
rho = interp1(array.rho_bp(:, 1), array.rho_bp(:, 2), off_mhz / tx_bw_mhz, "linear", 0);
% EQ: gain (dBi) = element gain + 10*log10(n_elem_sub) + 10*log10(1 + rho*(n_mn - 1))
gain = array.g_elem_dbi + 10*log10(array.n_elem_sub) + 10*log10(1 + rho*(array.n_mn - 1));
% OUTPUT: boresight EIRP density (dBm/MHz) at each one-sided offset, before any mitigation
eirp_dbm_mhz = psd + gain;
end
