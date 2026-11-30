-- A red-black tree implementation in Ada based on Julienne Walker's tutorial.
-- The standard library already implements this, but this is for educational purposes.
generic
   type Element_Type is private;
   with function "<" (Left, Right : Element_Type) return Boolean is <>;
package RB_Trees is
   type Tree is private;
   procedure Insert (T : in out Tree; Value : Element_Type);
   procedure Delete (T : in out Tree; K : Element_Type);
   function Contains (T : Tree; K : Element_Type) return Boolean;
   function Is_Empty (T : Tree) return Boolean;
   procedure Clear (T : in out Tree);
private
   type Side is (Left, Right);
   type Color is (Red, Black);

   type Node;
   type Node_Access is access Node;

   type Node_Link_Array is array (Side) of Node_Access;

   type Node is record
      Key : Element_Type;
      Node_Color : Color := Red;
      Link : Node_Link_Array;
   end record;

   type Tree is record
      Root : Node_Access := null;
   end record;
end RB_Trees;