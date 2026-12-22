classdef test_p2p_channel_match_rev1 < matlab.unittest.TestCase
    %TEST_P2P_CHANNEL_MATCH_REV1 Match assigned frequencies to a channel table.
    %   The channel table here is made up. Run with: runtests('test_p2p_channel_match_rev1')

    properties
        File
    end

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (TestMethodSetup)
        function make_table(tc)
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.File = fullfile(folder, "channels.csv");
            writelines(tc.lines(), tc.File);
        end
    end

    methods (Static)
        function t = lines()
            t = ["channel_id,freq_mhz,bandwidth_mhz,pair_freq_mhz,source_table,source_issue"; ...
                "X1,1010,30,1110,made up,"; "X1',1110,30,1010,made up,"; ...
                "Y4,1010,10,,made up,check"; "Z9,1026.875,2.5,,made up,"];
        end
    end

    methods (Test)
        function match_classes(tc)
            % 1010 at 30: X1. 1110 at 30: X1'. 1010 at 10: Y4. 1026.875 at 2.5: Z9.
            % 1010 at 5: a center, but no 5 MHz channel there. 1011.3: none. NaN: none.
            f = [1010; 1110; 1010; 1026.875; 1010; 1011.3; NaN];
            bw = [30; 30; 10; 2.5; 5; 30; 30];
            [id, m] = p2p_channel_match_rev1(f, bw, tc.File);
            tc.verifyEqual(id, ["X1"; "X1'"; "Y4"; "Z9"; ""; ""; ""]);
            tc.verifyEqual(m, [repmat("channel", 4, 1); "center_only"; "none"; "none"]);
        end

        function tolerance(tc)
            % 0.0005 MHz off is the channel; 0.005 MHz off isn't
            [~, m] = p2p_channel_match_rev1([1010.0005; 1010.005], [30; 30], tc.File);
            tc.verifyEqual(m, ["channel"; "none"]);
        end

        function empty_input(tc)
            [id, m] = p2p_channel_match_rev1(zeros(0, 1), zeros(0, 1), tc.File);
            tc.verifySize(id, [0 1]);
            tc.verifySize(m, [0 1]);
        end

        function errors(tc)
            tc.verifyError(@() p2p_channel_match_rev1(1010, 30, tc.File + "x"), "p2p:ChannelTable");
            L = tc.lines();
            writelines([L; "X2,1010,30,,made up,"], tc.File);           % 1010 at 30 twice
            tc.verifyError(@() p2p_channel_match_rev1(1010, 30, tc.File), "p2p:ChannelTable");
            writelines(erase(L, "bandwidth_mhz,"), tc.File);              % no bandwidth column
            tc.verifyError(@() p2p_channel_match_rev1(1010, 30, tc.File), "p2p:ChannelTable");
            writelines(L(1), tc.File);                                    % a header only (red team CR-05)
            tc.verifyError(@() p2p_channel_match_rev1(1010, 30, tc.File), "p2p:ChannelTable");
            writelines([L; "X3,1300,30,abc,made up,"], tc.File);          % a pair that isn't a number
            tc.verifyError(@() p2p_channel_match_rev1(1010, 30, tc.File), "p2p:ChannelTable");
            writelines([L; "X3,abc,30,,made up,"], tc.File);            % a frequency that isn't a number
            tc.verifyError(@() p2p_channel_match_rev1(1010, 30, tc.File), "p2p:ChannelTable");
        end
    end
end
