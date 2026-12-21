function disp_progress(app,label1)
    label1=char(label1);   % a string in a cell isn't a valid TextArea value

    if isa(app,'double')
        label1
        %pause(0.01)
    else
        if isvalid(app.TextArea)
            % Text box exists
            app.TextArea.Value={label1};
            pause(0.01)

        else
            % Text box does not exist
        end

    end

end