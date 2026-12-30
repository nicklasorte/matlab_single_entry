function limit_dbm = rx_limit_rev1(app, header, row, ratio_name)
%RX_LIMIT_REV1 The exact interference limit at the antenna, for a row with limit_rule exact.
%   limit_dbm = RX_LIMIT_REV1(app, header, row) returns the limit (dBm in
%   rx_if_bw_mhz, at the receive antenna) of one cell_sim_data row, or [] when
%   limit_rule is blank. [] means the older formula, with its -138.7 dBm
%   constant and its rounding to a whole dB.
%   RX_LIMIT_REV1(app, header, row, "second_in_ratio") uses that ratio.
%
%     N     = 10*log10(k*T0*B) + 30 + NF    dBm at the receiver
%     limit = N + I/N + rx_loss_dB + X_POL_dB + fdr_dB - G
%   k is 1.380649e-23 J/K (SI), T0 is 290 K, B is rx_if_bw_mhz in Hz, NF is
%   rx_nf, and G is rx_ant_gain_mb. G is 0 for the two patterns that keep their
%   true gain in part 0. A positive rx_loss_dB (cable, radome) raises the
%   limit, so it makes a zone smaller. Blank means 0 dB.
%
%   It stops when
%     - limit_rule isn't blank or exact
%     - rx_loss_dB is filled in and limit_rule is blank
%     - rx_nf is blank. 0 is allowed, so the choice is always written down
%     - Noise_TempK isn't 290. A noise figure is defined at 290 K, and any other
%       temperature may already hold the noise figure
%     - another term is missing or isn't a finite number
%
%   Errors: single_entry:RxLimit. Built-ins: log10, ismember.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    header (1, :) string
    row (1, :) cell
    ratio_name (1, 1) string {mustBeMember(ratio_name, ["in_ratio", "second_in_ratio"])} = "in_ratio"
end
limit_dbm = [];
rule = cell_option_rev1(app, header, row, "limit_rule");
loss = cell_option_rev1(app, header, row, "rx_loss_dB");
if isempty(rule)
    if ~isempty(loss)
        error("single_entry:RxLimit", "rx_loss_dB is filled in, but limit_rule is blank, so the loss wouldn't be used. Set limit_rule to exact, or clear rx_loss_dB.");
    end
    return
elseif ~isequal(rule, "exact")
    error("single_entry:RxLimit", "limit_rule must be exact or blank.");
end
if isempty(loss)
    loss = 0;
end
value = @(name) finite_number(cell_option_rev1(app, header, row, name), name);
loss = finite_number(loss, "rx_loss_dB");
nf = value("rx_nf");
bw_mhz = value("rx_if_bw_mhz");
if loss < 0 || nf < 0 || bw_mhz <= 0
    error("single_entry:RxLimit", "rx_loss_dB (%g) and rx_nf (%g) can't be negative, and rx_if_bw_mhz (%g) must be positive.", loss, nf, bw_mhz);
end
if value("Noise_TempK") ~= 290
    error("single_entry:RxLimit", "limit_rule exact needs Noise_TempK 290, because rx_nf is defined at 290 K. For a system temperature, leave limit_rule blank.");
end
gain = 0;
pattern = cell_option_rev1(app, header, row, "Antenna_Pattern_Str");
if isempty(pattern) || ~ismember(pattern, ["itu_antenna_appendix8_annex3", "itu_antenna_aperec015v01"])
    gain = value("rx_ant_gain_mb");
end
noise_dbm = 10*log10(1.380649e-23*290*bw_mhz*1e6) + 30 + nf;
limit_dbm = noise_dbm + value(ratio_name) + loss + value("X_POL_dB") + value("fdr_dB") - gain;
end

function v = finite_number(v, name)
if ~(isnumeric(v) && isscalar(v) && isreal(v) && isfinite(v))
    error("single_entry:RxLimit", "limit_rule exact needs %s, one finite number.", name);
end
v = double(v);
end
