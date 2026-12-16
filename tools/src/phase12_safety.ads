with Phase12_Baseline;

package Phase12_Safety is
   --  Read-only safety evidence validation. This supplies no native completion or integration authority.
   procedure Verify
     (Index_Path : String; Expected : Phase12_Baseline.Bindings; Producer_Parent : String);
   --  Check the schema-1 source-bound index, all sixteen retained outcomes, evidence bytes and source assertions.
   --  Current source and producer identities must match the independently qualified baseline inputs.
   --  Historical executions retain their actual runtime; negative safety outcomes must remain negative.
   --  @param Index_Path The reviewed safety index.
   --  @param Expected Independently qualified producer identities.
   --  @param Producer_Parent The fixed producer repositories used by the independent native verifier.
   --  @exception Constraint_Error Missing, unsupported, substituted or inconsistent evidence.
end Phase12_Safety;
