with Ada.Unchecked_Deallocation;

-- Implementation based on code provided here: https://archive.ph/jLezl
package body RB_Trees is
   function Opposite (S : Side) return Side is
   begin
      case S is
         when Left => return Right;
         when Right => return Left;
      end case;
   end Opposite;

   function Is_Red (Node : Node_Access) return Boolean is
   begin
      return Node /= null and then Node.Node_Color = Red;
   end Is_Red;

   function Make_Node (Value : Element_Type) return Node_Access is
      New_Node : Node_Access;
   begin
      New_Node := new Node; -- Red by default.
      New_Node.Link (Left) := null;
      New_Node.Link (Right) := null;
      New_Node.Key := Value;
      return New_Node;
   end Make_Node;

   procedure Deallocate_Node is
      new Ada.Unchecked_Deallocation (Node, Node_Access);

   function Rotate (Direction : Side; Root : not null Node_Access)
   return not null Node_Access is
      Rotation_Direction : constant Side := Direction;
      Opposite_Direction : constant Side := Opposite (Direction);
      Save : not null Node_Access := Root.Link (Opposite_Direction);
   begin
      Root.Link (Opposite_Direction) := Save.Link (Rotation_Direction);
      Save.Link (Rotation_Direction) := Root;

      Root.Node_Color := Red;
      Save.Node_Color := Black;

      return Save;
   end Rotate;

   function Double_Rotate (Direction : Side; Root : not null Node_Access)
   return not null Node_Access is
      Rotation_Direction : constant Side := Direction;
      Opposite_Direction : constant Side := Opposite (Direction);
   begin
      Root.Link (Opposite_Direction) :=
         Rotate (Opposite_Direction, Root.Link (Opposite_Direction));
      return Rotate (Rotation_Direction, Root);
   end Double_Rotate;

   function Rebalance_After_Inserting (Root : Node_Access; Insert_Side : Side)
   return Node_Access;

   -- A helper for the Insert procedure
   function Recursive_Insert (Root : Node_Access; Value : Element_Type)
   return Node_Access is
      Insert_Side : Side;
   begin
      if Root = null then
         return Make_Node (Value);
      elsif Value /= Root.Key then -- Silently ignore duplicates.
         Insert_Side := (if Value < Root.Key then Left else Right);
         Root.Link (Insert_Side) :=
            Recursive_Insert (Root.Link (Insert_Side), Value);
         return Rebalance_After_Inserting (Root, Insert_Side);
      else 
         return Root;
      end if;
   end Recursive_Insert;

   function Rebalance_After_Inserting (Root : Node_Access; Insert_Side : Side)
   return Node_Access is
   begin
      if Is_Red (Root.Link (Insert_Side)) then
         if Is_Red (Root.Link (Opposite (Insert_Side))) then
            -- Red child and red uncle: recolor and propagate red upward
            Root.Node_Color := Red;
            Root.Link (Left).Node_Color := Black;
            Root.Link (Right).Node_Color := Black;
            return Root;
         elsif Is_Red (Root.Link (Insert_Side).Link (Insert_Side)) then
            return Rotate (Opposite (Insert_Side), Root);
         elsif Is_Red (Root.Link (Insert_Side).Link (Opposite (Insert_Side))) then
            return Double_Rotate (Opposite (Insert_Side), Root);
         end if;
      end if;
      return Root;
   end Rebalance_After_Inserting;

   procedure Insert (T : in out Tree; Value : Element_Type) is
   begin
      T.Root := Recursive_Insert (T.Root, Value);
      T.Root.Node_Color := Black;
   end Insert;

   -- The result given by a deletion from the tree.
   type Deletion_Result is record
      Root : Node_Access;
      Needs_Black_Fixup : Boolean;
   end record;

   -- Used by Recursive_Delete, but not a subprogram of it.
   function Fixup_After_Deleting (Root : Node_Access; Direction : Side)
   return Deletion_Result;

   function Recursive_Delete (Root : Node_Access; Deletion_Value : Element_Type)
   return Deletion_Result is
      Direction : Side;
      Child : Node_Access;
      Value_To_Delete : Element_Type := Deletion_Value;
      -- Deallocating Root directly gives an error.
      -- So this is just a helper variable.
      Root_To_Delete : Node_Access := Root;
      Result : Deletion_Result;
      function Tree_Max (Root : not null Node_Access)
      return not null Node_Access is
      begin
         if Root.Link (Right) = null then
            return Root;
         else
            return Tree_Max (Root.Link (Right));
         end if;
      end Tree_Max;
      function Has_Two_Children (N : not null Node_Access) return Boolean is
      begin 
         return N.Link (Left) /= null and then N.Link (Right) /= null;
      end Has_Two_Children;
   begin
      if Root = null then 
         return (Root => null, Needs_Black_Fixup => False);
      end if;

      if Root.Key = Value_To_Delete then
         if not Has_Two_Children (Root) then 
            Direction := (if Root.Link (Left) = null then Right else Left);
            Child := Root.Link (Direction);

            if Root.Node_Color = Black then
               if not Is_Red (Child) then
                  Deallocate_Node (Root_To_Delete);
                  return (Root => Child, Needs_Black_Fixup => True);
               end if;
               -- If Child is Red, then it is not null.
               -- Therefore, we can safely change it to Black.
               Child.Node_Color := Black;
            end if;

            Deallocate_Node (Root_To_Delete);
            return (Root => Child, Needs_Black_Fixup => False);
         else
            -- We replace this node with its in-order predecessor.
            Child := Tree_Max (Root.Link (Left));
            Root.Key := Child.Key;
            Value_To_Delete := Child.Key;
            -- The predecessor lies in the left subtree. Since Root.Key and
            -- Value_To_Delete are now equal, the next direction test will
            -- choose Left to recurse and remove the former predecessor node.
            pragma Assert (Root.Key = Value_To_Delete);
         end if;
      end if;
      Direction := (if Root.Key < Value_To_Delete then Right else Left);
      Result := Recursive_Delete (Root.Link (Direction), Value_To_Delete);
      Root.Link (Direction) := Result.Root;

      if Result.Needs_Black_Fixup then
         return Fixup_After_Deleting (Root, Direction);
      end if;
      return (Root => Root, Needs_Black_Fixup => False);
   end Recursive_Delete;

   function Fixup_After_Deleting (Root : Node_Access; Direction : Side)
   return Deletion_Result is
      Parent : Node_Access := Root;
      Subtree_Root : Node_Access := Root;
      Sibling : Node_Access := Root.Link (Opposite (Direction));
      Save : Color;
      Valid_Black_Height : Boolean := False;
   begin
      -- Red sibling.
      -- Rotate it, and we get a black sibling.
      if Is_Red (Sibling) then
         Subtree_Root := Rotate (Direction, Parent);
         Sibling := Parent.Link (Opposite (Direction));
      end if;

      if Sibling /= null then

         -- Both children of the sibling are black.
         if not Is_Red (Sibling.Link (Left)) and then
            not Is_Red (Sibling.Link (Right))
         then
            if Is_Red (Parent) then
               Valid_Black_Height := True;
            end if;

            Parent.Node_Color := Black;
            Sibling.Node_Color := Red;

         -- At least one child of the sibling is red.
         else
            Save := Parent.Node_Color;

            if Is_Red (Sibling.Link (Opposite (Direction))) then
               -- Far nephew is red, so we do a single rotation.
               Parent := Rotate (Direction, Parent);
            else
               -- Near nephew is red, hence we do a double rotation.
               Parent := Double_Rotate (Direction, Parent);
            end if;

            Parent.Node_Color := Save;
            Parent.Link (Left).Node_Color := Black;
            Parent.Link (Right).Node_Color := Black;

            Valid_Black_Height := True;
         end if;
      end if;

      -- Return the root of the rebalanced subtree.
      if Subtree_Root = Root then
         Subtree_Root := Parent;
      else
         Subtree_Root.Link (Direction) := Parent;
      end if;

      return
         (Root => Subtree_Root, Needs_Black_Fixup => not Valid_Black_Height);
   end Fixup_After_Deleting;

   procedure Delete (T : in out Tree; K : Element_Type) is
   begin
      T.Root := Recursive_Delete (T.Root, K).Root;
      if T.Root /= null then
         T.Root.Node_Color := Black;
      end if;
   end Delete;

   function Contains (T : Tree; K : Element_Type) return Boolean is
      Current : Node_Access := T.Root;
   begin
      while Current /= null loop
         if K = Current.Key then
            return True;
         elsif K < Current.Key then
            Current := Current.Link (Left);
         else
            Current := Current.Link (Right);
         end if;
      end loop;

      return False;
   end Contains;

   function Is_Empty (T : Tree) return Boolean is
   begin
      return T.Root = null;
   end Is_Empty;

   procedure Clear (T : in out Tree) is
      procedure Recursive_Clear (N : in out Node_Access) is
      begin
         if N /= null then
            Recursive_Clear (N.Link (Left));
            Recursive_Clear (N.Link (Right));
            Deallocate_Node (N);
         end if;
      end;
   begin
      Recursive_Clear (T.Root);
   end Clear;
end RB_Trees;
