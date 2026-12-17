with Quality_Manager.CLI;

--  Versioned dependency reports over retained coordinator evidence.
package Quality_Manager.Storage.Portfolio.Reports is
   Usage : constant String :=
     "quality-manager dependencies ACTION --database PATH --coordinator ID --assessment ID --generation N"
     & ASCII.LF & "  refresh --registry PATH [--context PROJECT TEST|BUILD|TOOL ROOT]..."
     & ASCII.LF & "  graph"
     & ASCII.LF & "  show --project PROJECT"
     & ASCII.LF & "  impact --registry PATH --work WORK --candidate ID"
     & ASCII.LF & "  verify --registry PATH --work WORK --candidate ID --qualification SHA256"
     & ASCII.LF & "Reports use JSON. Only refresh writes a graph.";
   function Run (Arguments : CLI.Argument_Vectors.Vector) return String;
   --  Raise Unavailable on unsupported requests, missing evidence or identity mismatch.
end Quality_Manager.Storage.Portfolio.Reports;
