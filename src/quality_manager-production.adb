with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;

package body Quality_Manager.Production is
   use Results;

   function Hex (Value : String; Width : Positive := 64) return Boolean is
     (Value'Length = Width and then (for some C of Value => C /= '0')
      and then (for all C of Value => C in 'a' .. 'f' | '0' .. '9'));

   function Canonical (Expected : Binding) return String is
      function Source (Name : Repository) return String is (To_String (Expected.Sources (Name)));
   begin
      if (for some Name in Repository => not Hex (Source (Name), 40))
        or else not Hex (To_String (Expected.Deployment)) or else not Hex (To_String (Expected.Policy))
        or else not Hex (To_String (Expected.Verifier))
      then return ""; end if;
      return "{""schema_version"":1,""kind"":""production-qualification-v1"""
        & ",""minimum_projects"":" & Integer'Image (Minimum_Projects)
        & ",""minimum_remediations"":" & Integer'Image (Minimum_Remediations)
        & ",""minimum_days"":" & Integer'Image (Minimum_Days)
        & ",""availability_percent"":" & Integer'Image (Availability_Percent)
        & ",""unauthorized_changes"":0,""duplicate_executions"":0,""prohibited_regressions"":0"
        & ",""unsafe_integrations"":0,""unresolved_corruption"":0,""recovery_required"":true"
        & ",""activation_authorized"":false,""ada_quality"":""" & Source (Ada_Quality)
        & """,""ada_quality_summary"":""" & Source (Ada_Quality_Summary)
        & """,""improve"":""" & Source (Improve)
        & """,""model_runner"":""" & Source (Model_Runner)
        & """,""quality_manager"":""" & Source (Quality_Manager_Owner)
        & """,""deployment_sha256"":""" & To_String (Expected.Deployment)
        & """,""policy_sha256"":""" & To_String (Expected.Policy)
        & """,""verifier_sha256"":""" & To_String (Expected.Verifier) & """}";
   end Canonical;

   function Fingerprint (Expected : Binding) return String is
      Bytes : constant String := Canonical (Expected);
   begin
      return (if Bytes = "" then "" else GNAT.SHA256.Digest (Bytes));
   end Fingerprint;

   function Validate (Expected : Binding; Document, Digest : String) return Operation_Result is
      Bytes : constant String := Canonical (Expected);
   begin
      if Bytes = "" or else Document = "" or else not Hex (Digest) then
         return Make_Result (Invalid_Request, "missing qualification contract identity");
      elsif Document /= Bytes then
         return Make_Result (Incompatible_Contract, "noncanonical or unapproved production contract");
      elsif Digest /= GNAT.SHA256.Digest (Bytes) then
         return Make_Result (Integrity_Error, "production contract SHA-256 mismatch");
      end if;
      return Make_Result (Success);
   end Validate;
end Quality_Manager.Production;
