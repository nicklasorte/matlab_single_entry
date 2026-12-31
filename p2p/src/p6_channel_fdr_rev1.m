function fdr_dB = p6_channel_fdr_rev1(app, edges_mhz, limits, rx_bw_mhz, freq_mhz, o, opts)
%P6_CHANNEL_FDR_REV1 FDR of a base station on each channel against each receive frequency.
%   fdr_dB = P6_CHANNEL_FDR_REV1(app, edges_mhz, limits, rx_bw_mhz, freq_mhz, o)
%     edges_mhz  channels by 2: low and high edge
%     limits     out-of-band emissions of the base station, M by 3: low MHz, high
%                MHz, and limit in dBm/MHz conducted, at absolute frequencies. The
%                rows must cover every frequency outside the channel. The array
%                gain is added, as in the run
%     rx_bw_mhz  receiver bandwidth, n by 1
%     freq_mhz   n by F receive frequencies, NaN where there is none
%     o          p6_run_options_rev1
%   Name-value options
%     down_dB    []; or dB below the channel's own level, in place of limits at
%                every frequency inside band_mhz. Outside the band, limits still apply
%     band_mhz   [7125 7400]
%   Returns n by F by channels (dB), NaN where there's no frequency. It's relative to
%   the power inside the channel, not the total that SM.337 uses, because the
%   channel's EIRP is the power inside it.
%   The conducted power per MHz is the run's. The mask has one side, so a receive
%   frequency below a channel's center uses the limits below the channel, mirrored.
%   The limits hold out to 2.5 times the run's bandwidth (687.5 MHz for 275).
%
%   Errors: p2p:Part6Inputs, and those of oobe_eirp_mask_rev1 and
%   fdr_receivers_rev1.
%
%   Built-ins: none for FDR. Library: oobe_eirp_mask_rev1, fdr_mask_from_psd_rev1,
%   fdr_receivers_rev1 (FDR_itu_337).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    edges_mhz (:, 2) double {mustBeFinite, mustBeNonempty}
    limits (:, 3) double {mustBeNonNan, mustBeNonempty}
    rx_bw_mhz (:, 1) double {mustBePositive}
    freq_mhz (:, :) double
    o (1, 1) struct
    opts.down_dB double {mustBeScalarOrEmpty, mustBePositive} = []
    opts.band_mhz (1, 2) double = [7125 7400]
end
if any(edges_mhz(:, 2) <= edges_mhz(:, 1))
    error("p2p:Part6Inputs", "Each channel needs a low edge below its high edge.");
end
C = size(edges_mhz, 1);
[n, F] = size(freq_mhz);
extent = 2.5 * o.tx_bw_mhz;
bw_all = repmat(rx_bw_mhz, 1, F);
fdr_dB = NaN(n, F, C);
for c = 1:C                                                   % one mask for each channel and side
    lo = edges_mhz(c, 1);
    hi = edges_mhz(c, 2);
    center = (lo + hi)/2;
    width = hi - lo;
    page = NaN(n, F);
    for upper = [true false]
        k = isfinite(freq_mhz) & (freq_mhz >= center) == upper;
        if ~any(k, "all")
            continue
        end
        seg = limits;
        edge = opts.band_mhz(2);
        if ~upper                                             % mirror the lower side onto the upper
            seg = [2*center - limits(:, [2 1]), limits(:, 3)];
            edge = 2*center - opts.band_mhz(1);
        end
        cut = seg(:, 1) < edge & seg(:, 2) > edge;            % a boundary at the band edge
        seg = [seg(~cut, :); [seg(cut, 1), repmat(edge, nnz(cut), 1), seg(cut, 3)]; [repmat(edge, nnz(cut), 1), seg(cut, 2:3)]];
        seg(:, 1) = max(seg(:, 1), hi);
        seg = seg(seg(:, 2) > seg(:, 1), :);
        [x, eirp] = oobe_eirp_mask_rev1(app, width, center, o.cond_pwr_dbm + 10*log10(width/o.tx_bw_mhz), seg, ...
            struct(df_max_factor=extent/width));
        if ~isempty(opts.down_dB)
            eirp(x > width/2 & x <= edge - center + 1e-9) = eirp(1) - opts.down_dB;
        end
        if max(eirp) > eirp(1) + 1e-9
            error("p2p:Part6Inputs", "A limit outside %g-%g MHz is above the channel's own level.", lo, hi);
        end
        [off, att] = fdr_mask_from_psd_rev1(x, eirp);
        % EQ: channel FDR (dB) = SM.337 FDR - leakage, so the reference power is the power in the channel
        page(k) = fdr_receivers_rev1(app, off, att, o.rx_if_norm, o.rx_loss_db, bw_all(k), abs(freq_mhz(k) - center), ...
            tx_slope_db_dec=o.tx_slope_db_dec, rx_slope_db_dec=o.rx_slope_db_dec) - leakage_db(off, att, width/2, o.tx_slope_db_dec);
    end
    fdr_dB(:, :, c) = page;
end
end

function db = leakage_db(off, att, half, slope)
% Total emitted power over the power in the channel. SM.337's FDR is against the
% total, but the channel's EIRP is the power in the channel, so the leakage would
% count twice (2.2 dB for a limit of 20 dB down across the band; 0.01 dB for 45).
[x, i] = sort(off);
p = 10.^(-att(i)/10);
out = x > half;
x = x(out);
p = p(out);
tail = p(end)*x(end)/(-slope/10 - 1);                         % past the last point the curve falls at slope dB a decade
% EQ: leakage (dB) = 10*log10(1 + power outside the channel / power in the channel)
db = 10*log10(1 + (trapz(x, p) + tail)/half);
end
