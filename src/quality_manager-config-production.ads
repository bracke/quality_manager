private package Quality_Manager.Config.Production is
   --  Parses bounded strict versioned production JSON without external side effects.

   procedure Parse (Text : String; Item : out Settings; Result : out Quality_Manager.Results.Operation_Result);
   --  Publish conservative defaults until the complete contract passes validation.
   --  @param Text UTF-8 production configuration JSON, limited to 64 KiB and depth eight.
   --  @param Item Entire validated settings record, or defaults on refusal.
   --  @param Result Normalized compatibility or field-validation outcome.
end Quality_Manager.Config.Production;
