return function(mock)
    local m=mock.methods
    function m:EnableMouseWheel(on) assert(not InCombatLockdown()) self.wheel=on end
    function m:SetScrollChild(child) assert(not InCombatLockdown()) self.child=child end
    function m:UpdateScrollChildRect() assert(not InCombatLockdown()) end
    function m:SetAlpha(a) self.alpha=a end
    for _,k in ipairs({"Text","Value","MinMaxValues","TextColor","VertexColor","StatusBarColor"}) do
        m["Set"..k]=function(f,v,...) f[k]=v end
    end
end
